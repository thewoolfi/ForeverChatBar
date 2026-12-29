-- ForeverChatBar: chat types, channels and the chat input.
--
-- Taint: the game remembers which values addon code wrote, and refuses what it keeps to itself when
-- it meets one on the way - the player's own messages in a fight, the gamepad's buttons. An input
-- that addon code opened is such a value until the next /reload (1.0.0 opened it). So this addon never
-- opens or focuses the chat input:
--   * a click on a button lands on an invisible chat link, and the game opens the input itself, as
--     for a click on a name or a channel in the chat window ("Link buttons");
--   * a key bound to a button is handed to the game's own "Open Chat" or "Reply" ("Keys");
--   * what this file sets on the input are attributes (which chat, whom to whisper): the game reads
--     them back without taint.
-- It never writes Lua fields on the game's frames or tables, never puts a slash command into the
-- input, never hooks chat functions and never edits chat window channel lists.
local _, FCB = ...
local L = FCB.L

local Chat = {}
FCB.Chat = Chat

local HOME = LE_PARTY_CATEGORY_HOME or 1
local INSTANCE = LE_PARTY_CATEGORY_INSTANCE or 2
local MAX_CHANNELS = (Constants and Constants.ChatFrameConstants and Constants.ChatFrameConstants.MaxChatChannels) or 20
Chat.MAX_CHANNELS = MAX_CHANNELS

---------------------------------------------------------------------------
-- Chat types
---------------------------------------------------------------------------
local function CanRaidWarn()
    if not IsInRaid() then return false end
    return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
        or (IsEveryoneAssistant ~= nil and IsEveryoneAssistant()) or false
end

local function CanOfficer()
    if not IsInGuild() then return false end
    local gi = C_GuildInfo
    if not gi then return false end
    return (gi.IsGuildOfficer and gi.IsGuildOfficer()) or (gi.CanEditOfficerNote and gi.CanEditOfficerNote()) or false
end

-- The fixed buttons, in bar order (as in the old ChatBar). `name`: the game's own text for the
-- chat type, with an English fallback; `slash`: its command for the tooltip.
Chat.TYPES = {
    { key = "SAY", name = "SAY", fallback = "Say", slash = "SLASH_SAY1" },
    { key = "YELL", name = "YELL", fallback = "Yell", slash = "SLASH_YELL1" },
    { key = "PARTY", name = "PARTY", fallback = "Party", slash = "SLASH_PARTY1",
      available = function() return IsInGroup(HOME) end },
    { key = "RAID", name = "RAID", fallback = "Raid", slash = "SLASH_RAID1",
      available = function() return IsInRaid(HOME) end },
    { key = "RAID_WARNING", name = "RAID_WARNING", fallback = "Raid Warning", slash = "SLASH_RAID_WARNING1",
      available = CanRaidWarn },
    { key = "INSTANCE_CHAT", name = "INSTANCE_CHAT", fallback = "Instance", slash = "SLASH_INSTANCE_CHAT1",
      available = function() return IsInGroup(INSTANCE) end },
    { key = "GUILD", name = "GUILD", fallback = "Guild", slash = "SLASH_GUILD1",
      available = function() return IsInGuild() end },
    { key = "OFFICER", name = "OFFICER", fallback = "Officer", slash = "SLASH_OFFICER1",
      available = CanOfficer },
    { key = "WHISPER", name = "WHISPER", fallback = "Whisper", slash = "SLASH_WHISPER1" },
    { key = "EMOTE", name = "EMOTE", fallback = "Emote", slash = "SLASH_EMOTE1" },
}
Chat.BY_KEY = {}
for _, t in ipairs(Chat.TYPES) do Chat.BY_KEY[t.key] = t end

function Chat.TypeName(key)
    local t = Chat.BY_KEY[key]
    if not t then return key end
    local text = _G[t.name]
    if type(text) ~= "string" or text == "" then text = L[t.fallback] end
    return text
end

function Chat.Slash(key)
    local t = Chat.BY_KEY[key]
    local text = t and _G[t.slash]
    return type(text) == "string" and text or nil
end

function Chat.Available(key)
    local t = Chat.BY_KEY[key]
    if not t then return false end
    if not t.available then return true end
    local ok, result = pcall(t.available)
    return ok and result == true
end

-- The chat colour the player set up (Esc > Chat settings), white if unknown.
function Chat.Color(key)
    local info = ChatTypeInfo and ChatTypeInfo[key]
    if info and type(info.r) == "number" then return info.r, info.g, info.b end
    return 1, 1, 1
end

---------------------------------------------------------------------------
-- Channels
---------------------------------------------------------------------------
local function FirstWord(text)
    return text:match("^%s*([^%s%-:]+)") or text
end

-- One channel by its number, or nil if the player is not in it.
function Chat.Channel(id)
    local num, name, _, isCommunity = GetChannelName(id)
    if FCB.IsSecret(num) or type(num) ~= "number" or num <= 0 then return nil end
    local ch = { id = num, community = isCommunity == true }
    name = FCB.Plain(name)
    if name then
        local display = name
        if ch.community and ChatFrameUtil and ChatFrameUtil.ResolveChannelName then
            local ok, resolved = pcall(ChatFrameUtil.ResolveChannelName, name)
            display = ok and FCB.Plain(resolved) or name
        end
        ch.name, ch.display = name, display
        ch.base = FirstWord(display) -- "General - Elwynn Forest" and "General - Stormwind" are one button
    else
        ch.display = L["Channel %d"]:format(num)
    end
    return ch
end

-- The channels the player is in, by number.
function Chat.Channels()
    local list = {}
    for i = 1, MAX_CHANNELS do
        local ch = Chat.Channel(i)
        if ch and ch.id == i then list[#list + 1] = ch end
    end
    return list
end

function Chat.ChannelKey(id) return "CHANNEL" .. id end

function Chat.ChannelID(key)
    local id = type(key) == "string" and key:match("^CHANNEL(%d+)$")
    return id and tonumber(id) or nil
end

-- Button text for a channel: its number, or the first letter of its name.
function Chat.ChannelLabel(ch)
    if FCB.Get("channelNumbers") or not ch.base then return tostring(ch.id) end
    -- first UTF-8 character, not the first byte (Cyrillic names)
    return ch.base:match("^[%z\1-\127\194-\244][\128-\191]*") or tostring(ch.id)
end

---------------------------------------------------------------------------
-- Whisper targets (never a secret value: those stay inside Blizzard's code)
---------------------------------------------------------------------------

-- Name and kind ("WHISPER" or "BN_WHISPER"); nil if there is nobody. Third result: true if there is
-- somebody, but the game keeps the name secret (its own function can't even compare one for us).
local function Person(ask)
    if not ask then return nil end
    local ok, name, kind = pcall(ask)
    if not ok or FCB.IsSecret(name) then return nil, nil, true end
    name = FCB.Plain(name)
    if not name then return nil end
    if FCB.IsSecret(kind) or kind ~= "BN_WHISPER" then kind = "WHISPER" end
    return name, kind
end

-- Who whispered the player last.
function Chat.LastTell()
    return Person(ChatFrameUtil and ChatFrameUtil.GetLastTellTarget)
end

-- Whom the player whispered last.
function Chat.LastTold()
    return Person(ChatFrameUtil and ChatFrameUtil.GetLastToldTarget)
end

local function TargetName()
    if not (UnitExists("target") and UnitIsPlayer("target")) or UnitIsUnit("target", "player") then return nil end
    if not UnitIsFriend("player", "target") then return nil end
    return FCB.Plain(GetUnitName("target", true))
end

-- The targeted player, if they can be whispered (nil if the game keeps the target secret).
function Chat.TargetName()
    local ok, name = pcall(TargetName)
    return ok and name or nil
end

---------------------------------------------------------------------------
-- Chat links: what a click on a button opens
---------------------------------------------------------------------------

-- A slash command without its slash, or nil: "SLASH_GUILD1" -> "g".
local function Command(name)
    local slash = _G[name]
    return type(slash) == "string" and slash:match("^/([^:|]+)$") or nil
end

-- The link the chat window has on a person's name.
local function PersonLink(name, kind)
    if not name then return nil end
    if kind ~= "BN_WHISPER" then return "player:" .. name end
    local id = BNet_GetBNetIDAccount and BNet_GetBNetIDAccount(name)
    if FCB.IsSecret(id) or not id then return nil end
    return ("BNplayer:%s:%s:0:BN_WHISPER:%s"):format(name, id, name)
end

-- The whisper button's link. mode: nil = answer the last whisper, else the person whispered last,
-- else "/w " for the player to add the name; "reply", "retell", "target", "new" = that choice only
-- (nil if there is nobody).
function Chat.WhisperLink(mode)
    if not mode or mode == "reply" then
        local name, kind, secret = Chat.LastTell()
        -- the menu names the person, so its link does too: another whisper may come while it is open
        local link = mode and PersonLink(name, kind)
        -- "/r": the game knows who it is, a secret name too
        if not link and (name or secret) then link = Command("SLASH_REPLY1") and "channel:" .. Command("SLASH_REPLY1") end
        if link or mode then return link or nil end
    end
    if not mode or mode == "retell" then
        local link = PersonLink(Chat.LastTold())
        if link or mode then return link end
    end
    if mode == "target" then return PersonLink(Chat.TargetName()) end
    local whisper = Command("SLASH_SMART_WHISPER1")
    return whisper and "channel:" .. whisper .. " " or nil
end

-- The link of a button of the bar, or nil.
function Chat.ButtonLink(key)
    if key == "WHISPER" then return Chat.WhisperLink() end
    local id = Chat.ChannelID(key)
    if id then return "channel:channel:" .. id end
    local t = Chat.BY_KEY[key]
    local command = t and Command(t.slash)
    return command and "channel:" .. command or nil
end

---------------------------------------------------------------------------
-- What the player had typed
--
-- The game opens a chat by putting its command into the input ("/g") and taking it out again a
-- frame later, and the text typed before is gone. So it is remembered when the mouse goes down on a
-- button and inserted again once the input is empty: at once, or when a name was added to "/w ".
-- (The text is the one thing of the input addons may change: the game calls them to edit it just
-- before it sends a message.)
---------------------------------------------------------------------------
local GIVE_UP = 0.5 -- seconds: the game has changed the text by then, or it won't
local kept, keptUntil

-- The input, if it is open.
local function OpenInput()
    return ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow() or nil
end

local function KeepText()
    local editBox = OpenInput()
    local text = editBox and FCB.Plain(editBox:GetText())
    -- (over a half-typed command: what was kept before it still is)
    if text and text:sub(1, 1) ~= "/" then kept = text end
end

local function PutBack()
    local editBox = kept and OpenInput()
    local text = editBox and editBox:GetText()
    if FCB.IsSecret(text) or type(text) ~= "string" then
        kept = nil -- the input was closed
    elseif text == "" then
        editBox:Insert(kept) -- (never a slash command: the game finds nothing to do in it)
        kept = nil
    elseif text:sub(1, 1) == "/" then
        C_Timer.After(0.05, PutBack) -- the player is typing the name
    elseif text == kept and GetTime() < keptUntil then
        C_Timer.After(0, PutBack) -- the game hasn't got to it yet
    else
        kept = nil -- it is still there, or the player typed something else
    end
end

---------------------------------------------------------------------------
-- Link buttons
--
-- A button from the game's template for frames with links, with an invisible chat link over all of
-- it. A click on the link runs the game's code alone; so the template's OnHyperlinkClick is never
-- replaced or hooked, and nothing of ours runs on the click itself.
-- The link takes the mouse away from its button: OnMouseDown, OnMouseUp and OnClick don't run and
-- OnEnter/OnLeave flicker. So while the mouse is on it the button looks for itself, and calls its
--   OnOver(over)   the mouse came (true) or went      OnPress(down)     a mouse button went down or up
--   OnLook()       every frame while nothing is down  OnPressed(which)  pressed and let go on it
-- OnClick only runs where there is no link.
---------------------------------------------------------------------------
local COVERED = 0.2 -- seconds under another window until the mouse counts as gone
local over          -- the link button under the mouse
local pressed, pressedWith
local mouse = CreateFrame("Frame")

-- Another window can lie over the button; then the mouse is on that one.
local function IsCovered(b)
    local frames = GetMouseFoci and GetMouseFoci()
    if not (frames and frames[1] and DoesAncestryIncludeAny) then return false end
    local ok, onButton = pcall(DoesAncestryIncludeAny, b, frames)
    return not (ok and onButton)
end

local function SwitchLink(b, on)
    if b.linkOff == not on then return end
    b.linkOff = not on
    for _, text in ipairs(b.linkTexts) do text:SetShown(on) end
    if b.SetHyperlinksEnabled then b:SetHyperlinksEnabled(on) end
end

local function Release()
    local b = pressed
    pressed, pressedWith = nil, nil
    if b then b:OnPress(false) end
    return b
end

local function Leave(b)
    if over ~= b then return end
    over = nil
    b:SetScript("OnUpdate", nil)
    if pressed == b then Release() end
    SwitchLink(b, true)
    b:OnOver(false)
end

local function Look(b)
    if not b:IsMouseOver() then return Leave(b) end
    if IsCovered(b) then
        b.coveredSince = b.coveredSince or GetTime()
        if GetTime() - b.coveredSince > COVERED then return Leave(b) end
    else
        b.coveredSince = nil
    end
    -- off while the right button is down: that click is for our menu, the game has its own for links
    SwitchLink(b, not IsMouseButtonDown("RightButton"))
    if not pressed then b:OnLook() end -- (never a new link between the press and the release)
end

local function Enter(b)
    if over == b then return end
    if over then Leave(over) end
    over = b
    b.coveredSince = nil
    b:SetScript("OnUpdate", Look)
    b:OnLook()
    b:OnOver(true)
end

mouse:RegisterEvent("GLOBAL_MOUSE_DOWN")
mouse:RegisterEvent("GLOBAL_MOUSE_UP")
mouse:SetScript("OnEvent", function(_, event, which)
    local isOn = over and over:IsVisible() and over:IsMouseOver() and not IsCovered(over)
    if event == "GLOBAL_MOUSE_DOWN" then
        if not isOn or pressed or (which ~= "LeftButton" and which ~= "RightButton") then return end
        pressed, pressedWith = over, which
        if which == "RightButton" then
            SwitchLink(over, false)
        elseif over.link then
            KeepText()
        end
        over:OnPress(true)
    elseif pressed and which == pressedWith then
        local b = Release()
        if not isOn or over ~= b then return end
        if which == "LeftButton" and b.link then
            keptUntil = GetTime() + GIVE_UP
            PutBack()
        end
        b:OnPressed(which)
    end
end)

local function Nothing() end

function Chat.CreateLinkButton(parent)
    local ok, b = pcall(CreateFrame, "Button", nil, parent, "InlineHyperlinkFrameTemplate")
    if not ok or not b then -- (the template is gone: a plain button, a click only points the input)
        ok, b = false, CreateFrame("Button", nil, parent)
    end
    b.linkTexts = {}
    for i = 1, ok and 2 or 0 do
        local text = b:CreateFontString(nil, "ARTWORK")
        text:SetFont(STANDARD_TEXT_FONT, 12, "")
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        text:SetPoint("LEFT", b, "LEFT", 0, 0)
        b.linkTexts[i] = text
    end
    b.OnOver, b.OnPress, b.OnLook, b.OnPressed = Nothing, Nothing, Nothing, Nothing
    b:SetScript("OnEnter", Enter)
    b:SetScript("OnHyperlinkEnter", Enter) -- instead of the template's tooltip of the link
    b:SetScript("OnHyperlinkLeave", nil)
    b:SetScript("OnHide", Leave)
    return b
end

local function WriteLink(b)
    local text = b.link and b.linkSpaces and ("|H%s|h%s|h"):format(b.link, b.linkSpaces) or ""
    for _, fontString in ipairs(b.linkTexts) do fontString:SetText(text) end
end

-- link: from Chat.ButtonLink or Chat.WhisperLink; nil: none, then the button's OnClick runs.
function Chat.SetLink(b, link)
    if b.link == link or not b.linkTexts[1] then return end
    b.link = link
    WriteLink(b)
end

-- The link's letters are spaces as tall as the button. They must not reach past it (they would take
-- the clicks of its neighbour), so they are as many as fit, twice: from the left end and, for what
-- is left over, up to the right end.
function Chat.FitLink(b, width, height)
    if (b.linkWidth == width and b.linkHeight == height) or not b.linkTexts[1] then return end
    b.linkWidth, b.linkHeight = width, height
    local first, second = b.linkTexts[1], b.linkTexts[2]
    first:SetFont(STANDARD_TEXT_FONT, height, "")
    second:SetFont(STANDARD_TEXT_FONT, height, "")
    first:SetText("..")
    local dots = first:GetStringWidth()
    first:SetText("." .. (" "):rep(20) .. ".") -- (spaces at the end of a text aren't measured)
    local space = (first:GetStringWidth() - dots) / 20
    if space <= 0 then space = height / 4 end
    local n = math.max(math.floor(width / space), 1)
    b.linkSpaces = (" "):rep(n)
    second:ClearAllPoints()
    second:SetPoint("LEFT", b, "LEFT", math.max(width - n * space, 0), 0)
    WriteLink(b)
end

---------------------------------------------------------------------------
-- Pointing the input at a chat without opening it
---------------------------------------------------------------------------

-- Where a button of the bar writes to: the chat type, its channel number or whisper target, and the
-- name to show. nil: nowhere (not in that channel, nobody to whisper).
local function Destination(key)
    if key == "WHISPER" then
        local name, kind = Chat.LastTell()
        if not name then name, kind = Chat.LastTold() end
        if not name then return nil end
        return kind, name, name
    end
    local id = Chat.ChannelID(key)
    if id then
        local ch = Chat.Channel(id)
        if not ch then return nil end
        return "CHANNEL", id, id .. ". " .. ch.display
    end
    if Chat.BY_KEY[key] then return key, nil, Chat.TypeName(key) end
end

local function Aim(editBox, chatType, target)
    editBox:SetAttribute("chatType", chatType)
    if chatType == "CHANNEL" then
        editBox:SetAttribute("channelTarget", target)
    elseif target then
        editBox:SetAttribute("tellTarget", target)
    end
end

-- For a key that can't be handed to the game (see "Keys") and a click that found no link: the input
-- is pointed at the chat, and the player opens it with Enter.
function Chat.Use(key)
    local chatType, target, name = Destination(key)
    local editBox = chatType and ChatFrameUtil and ChatFrameUtil.ChooseBoxForSend and ChatFrameUtil.ChooseBoxForSend()
    if not editBox then return false end
    Aim(editBox, chatType, target)
    if editBox == OpenInput() then
        editBox:UpdateHeader()
    else
        C_Timer.After(0.1, function()
            if not OpenInput() then FCB.Print(L["Press Enter to write to this chat: %s"]:format(name)) end
        end)
    end
    return true
end

---------------------------------------------------------------------------
-- Channel actions (the game refuses them while chat is restricted)
---------------------------------------------------------------------------
function Chat.CanManageChannels()
    return not FCB.InLockdown()
end

function Chat.ListMembers(id)
    local ch = Chat.Channel(id)
    if not (ch and ch.name) or not Chat.CanManageChannels() or not ListChannelByName then return false end
    ListChannelByName(ch.name)
    return true
end

function Chat.Leave(id)
    local ch = Chat.Channel(id)
    if not (ch and ch.name) or ch.community or not Chat.CanManageChannels() or not LeaveChannelByName then return false end
    LeaveChannelByName(ch.name)
    return true
end

---------------------------------------------------------------------------
-- Sticky chat types: after a message, Enter reopens the same chat
--
-- The game keeps this in ChatTypeInfo[type].sticky, but reads it right after sending, so a value of
-- ours there would taint the chat. The player's choices are carried out on the input's stickyType
-- attribute instead, as a message goes out.
---------------------------------------------------------------------------

-- All channels share one setting, as in the game; Battle.net whispers go with whispers.
function Chat.StickyKey(key)
    if key == "BN_WHISPER" then return "WHISPER" end
    return Chat.ChannelID(key) and "CHANNEL" or key
end

-- The game's own choice: 1, 0, or nil if it knows no such chat type.
local function GameSticky(stickyKey)
    local info = ChatTypeInfo and ChatTypeInfo[stickyKey]
    local value = info and info.sticky
    if value == 0 or value == 1 then return value end
end

function Chat.IsSticky(key)
    local stickyKey = Chat.StickyKey(key)
    return (FCB.db.sticky[stickyKey] or GameSticky(stickyKey)) == 1
end

function Chat.SetSticky(key, on)
    local stickyKey = Chat.StickyKey(key)
    local value, own = on and 1 or 0, GameSticky(stickyKey)
    if not own then return end
    -- saved only while it differs from the game's own choice
    FCB.db.sticky[stickyKey] = value ~= own and value or nil
end

-- At login: drop saved values that make no sense (any more).
function Chat.CheckSticky()
    for stickyKey, value in pairs(FCB.db.sticky) do
        local own = GameSticky(stickyKey)
        if not own or (value ~= 0 and value ~= 1) or value == own then FCB.db.sticky[stickyKey] = nil end
    end
end

-- The game's own call to addons, just before a message is sent.
local function BeforeSend(_, editBox)
    local chatType = editBox:GetAttribute("chatType")
    if FCB.IsSecret(chatType) or type(chatType) ~= "string" then return end
    local choice = FCB.db.sticky[Chat.StickyKey(chatType)]
    if choice == 1 then
        editBox:SetAttribute("stickyType", chatType) -- (the game leaves it alone: not sticky for it)
    elseif choice == 0 then
        -- the game makes this chat the sticky one now; a moment later the one before is back
        local before = editBox:GetAttribute("stickyType")
        if FCB.IsSecret(before) or type(before) ~= "string" or before == chatType then return end
        C_Timer.After(0, function()
            if editBox:GetAttribute("stickyType") ~= chatType then return end
            editBox:SetAttribute("stickyType", before)
            if editBox:GetAttribute("chatType") ~= chatType then return end
            editBox:SetAttribute("chatType", before)
            if editBox == OpenInput() then editBox:UpdateHeader() end
        end)
    end
end

---------------------------------------------------------------------------
-- Keys (Bindings.xml; Esc > Options > Keybindings > AddOns)
--
-- A key bound to one of our actions would run our code, and that may not open the input. So such a
-- key is handed to the game's own "Open Chat" ("Reply" for the whisper button) as long as it is
-- bound to us; when the input opens, the key that is down says which chat to point it at.
---------------------------------------------------------------------------
local ACTION = "FOREVERCHATBAR_"
local MODIFIERS = {
    ALT = "IsAltKeyDown", CTRL = "IsControlKeyDown", SHIFT = "IsShiftKeyDown", META = "IsMetaKeyDown",
    LALT = "IsLeftAltKeyDown", LCTRL = "IsLeftControlKeyDown", LSHIFT = "IsLeftShiftKeyDown",
    RALT = "IsRightAltKeyDown", RCTRL = "IsRightControlKeyDown", RSHIFT = "IsRightShiftKeyDown",
}
local ACTIONS = {} -- the bar's keys that have a key binding
for _, t in ipairs(Chat.TYPES) do ACTIONS[#ACTIONS + 1] = t.key end
for i = 1, 10 do ACTIONS[#ACTIONS + 1] = Chat.ChannelKey(i) end

BINDING_HEADER_FOREVERCHATBAR = "ForeverChatBar"
for _, key in ipairs(ACTIONS) do
    local id = Chat.ChannelID(key)
    _G["BINDING_NAME_" .. ACTION .. key] = id and L["Channel %d"]:format(id)
        or key == "WHISPER" and L["Whisper (reply)"] or Chat.TypeName(key)
end

local keyOwner = CreateFrame("Frame") -- the game keeps the handed keys under this frame
local handed = {}                     -- "ALT-G" -> { action = "GUILD", command = "OPENCHAT" }

-- The game's binding that does the work of one of ours now, or nil.
local function GameCommand(action)
    if action ~= "WHISPER" then return Destination(action) and "OPENCHAT" or nil end
    local name, _, secret = Chat.LastTell()
    if name or secret then return "REPLY" end
    name, _, secret = Chat.LastTold()
    return (name or secret) and "REPLY2" or nil
end

function Chat.UpdateKeys()
    if InCombatLockdown() then return end -- (refused then; done when the fight is over)
    local want, changed = {}, false
    for _, action in ipairs(ACTIONS) do
        local command
        for _, key in ipairs({ GetBindingKey(ACTION .. action) }) do
            command = command or GameCommand(action)
            -- (the wheel is never "down", it could not be told which chat it was turned for)
            if command and not key:find("MOUSEWHEEL", 1, true) then
                want[key] = { action = action, command = command }
                local old = handed[key]
                changed = changed or not old or old.action ~= action or old.command ~= command
            end
        end
    end
    for key in pairs(handed) do changed = changed or not want[key] end
    if not changed then return end
    ClearOverrideBindings(keyOwner)
    for key, to in pairs(want) do SetOverrideBinding(keyOwner, false, key, to.command) end
    handed = want
end

-- Is this key ("ALT-G", "BUTTON4") down? Returns the number of its modifiers, or nil.
local function Down(key)
    local count = 0
    while true do
        local name, rest = key:match("^(%u+)%-(.+)$")
        local isDown = name and MODIFIERS[name] and _G[MODIFIERS[name]]
        if not isDown then break end
        if not isDown() then return nil end
        key, count = rest, count + 1
    end
    local number = tonumber(key:match("^BUTTON(%d+)$"))
    local down
    if number then
        down = IsMouseButtonDown(number == 3 and "MiddleButton" or "Button" .. number)
    else
        down = IsKeyDown(key)
    end
    return down and count or nil, key
end

-- A key without Alt or Ctrl also types its letter into the input it opened: take it out again.
local function TakeLetterOut(editBox)
    local before = editBox:GetText()
    if FCB.IsSecret(before) or type(before) ~= "string" or before:sub(1, 1) == "/" then return end
    C_Timer.After(0, function()
        local now = editBox:GetText()
        if FCB.IsSecret(now) or type(now) ~= "string" then return end
        if strlenutf8(now) == strlenutf8(before) + 1 then editBox:SetText(before) end
    end)
end

-- The game's own call to addons as its input gets the keyboard.
local function OnFocus(_, editBox)
    local action, most, letter
    for key, to in pairs(handed) do
        local modifiers, plain = Down(key)
        if modifiers and to.command == "OPENCHAT" and (not most or modifiers > most) then
            action, most, letter = to.action, modifiers, #plain == 1
        end
    end
    if not action then return end
    local chatType, target = Destination(action)
    if chatType then Aim(editBox, chatType, target) end -- (the game shows it in the header next)
    if letter and not IsAltKeyDown() and not IsControlKeyDown() then TakeLetterOut(editBox) end
end

-- What Bindings.xml calls: only for a key that is not handed to the game.
function ForeverChatBar.Use(key)
    if Chat.Use(key) then return true end
    if key == "WHISPER" then FCB.Print(L["Nobody to whisper yet: click the Whisper button and type a name."]) end
    return false
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
FCB.On("FCB_LOADED", function()
    Chat.CheckSticky()
    if not (EventRegistry and EventRegistry.RegisterCallback) then return end
    EventRegistry:RegisterCallback("ChatFrame.OnEditBoxPreSendText", BeforeSend, Chat)
    EventRegistry:RegisterCallback("ChatFrame.OnEditBoxFocusGained", OnFocus, Chat)
end)

-- The whisper key depends on who whispered; the others on Bar.lua's refreshes (channels, groups).
for _, event in ipairs({
    "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
}) do
    FCB.On(event, function() FCB.Soon("keys", Chat.UpdateKeys) end)
end
