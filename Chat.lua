-- ForeverChatBar: chat types, channels and the chat input.
--
-- Taint: Forever runs the Midnight rule set, where the game blocks a player's own chat
-- message if the chat input's send path has been touched by addon code (during boss
-- encounters, keystones and PvP matches). So this file is the only place that touches the
-- input, and it does only what Blizzard's own chat menu does: pick the input, activate it,
-- set its chat type/target attributes and refresh its header. It never writes Lua fields on
-- Blizzard frames or tables, never hooks chat functions and never edits chat window channel
-- lists. The one Blizzard value it may change is ChatTypeInfo[type].sticky, and only for a
-- chat type the player changed in the menu (the game reads it after the message is sent).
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
local function Pair(name, kind)
    name = FCB.Plain(name)
    if not name then return nil end
    if FCB.IsSecret(kind) or (kind ~= "WHISPER" and kind ~= "BN_WHISPER") then kind = "WHISPER" end
    return name, kind
end

-- Who whispered the player last.
function Chat.LastTell()
    local cfu = ChatFrameUtil
    if not (cfu and cfu.GetLastTellTarget) then return nil end
    return Pair(cfu.GetLastTellTarget())
end

-- Whom the player whispered last.
function Chat.LastTold()
    local cfu = ChatFrameUtil
    if not (cfu and cfu.GetLastToldTarget) then return nil end
    return Pair(cfu.GetLastToldTarget())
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
-- The chat input
---------------------------------------------------------------------------
local function InputBox()
    local cfu = ChatFrameUtil
    if not (cfu and cfu.ChooseBoxForSend and cfu.ActivateChat) then return nil end
    return cfu.ChooseBoxForSend()
end

-- A left click anywhere takes the keyboard focus off the chat input (Blizzard's GLOBAL_MOUSE_DOWN
-- handler). With text typed the input stays active, just unfocused - then it is focused again too,
-- or what the player types next would go to the key bindings.
local function Activate(editBox)
    if ChatFrameUtil.GetActiveWindow() ~= editBox or not (editBox.HasFocus and editBox:HasFocus()) then
        ChatFrameUtil.ActivateChat(editBox)
    end
end

-- The input's own setters (attributes underneath); the bare attributes if a patch renames them.
local function SetInput(editBox, method, attribute, value)
    if editBox[method] then editBox[method](editBox, value) else editBox:SetAttribute(attribute, value) end
end

-- The whisper prompt ("/w ") this addon typed into the input, and the text it replaced.
local prompt, promptReplaced

-- Another button was clicked before a name was typed after our prompt: put the text back.
local function DropPrompt(editBox)
    if not prompt then return end
    if editBox:GetText() == prompt then editBox:SetText(promptReplaced or "") end
    prompt, promptReplaced = nil, nil
end

-- Point the chat input at `chatType` (with its channel number or whisper target) and focus it.
-- What the player has typed stays in the input.
function Chat.Open(chatType, target)
    local editBox = InputBox()
    if not editBox then return false end
    Activate(editBox)
    DropPrompt(editBox)
    SetInput(editBox, "SetChatType", "chatType", chatType)
    if chatType == "CHANNEL" then
        SetInput(editBox, "SetChannelTarget", "channelTarget", target)
    elseif target ~= nil then
        SetInput(editBox, "SetTellTarget", "tellTarget", target)
    end
    if editBox.UpdateHeader then editBox:UpdateHeader() end
    return true
end

-- A whisper with no known name: type "/w " so the player only adds the name.
function Chat.Prompt()
    local editBox = InputBox()
    if not editBox then return false end
    Activate(editBox)
    local slash = ((type(SLASH_SMART_WHISPER1) == "string" and SLASH_SMART_WHISPER1) or "/w") .. " "
    local text = editBox:GetText() or ""
    if text ~= slash then
        promptReplaced = (text:sub(1, 1) ~= "/") and text or nil -- a half-typed command is not kept
        editBox:SetText(slash)
    end
    prompt = slash
    return true
end

-- The whisper button. mode: nil = reply, else the person whispered last, else ask for a name;
-- "reply", "retell", "target", "new" = that choice only.
function Chat.Whisper(mode)
    local name, kind
    if mode == nil or mode == "reply" then name, kind = Chat.LastTell() end
    if (mode == nil and not name) or mode == "retell" then name, kind = Chat.LastTold() end
    if mode == "target" then name, kind = Chat.TargetName(), "WHISPER" end
    if name then return Chat.Open(kind, name) end
    return Chat.Prompt()
end

-- A button or key binding: "SAY", "WHISPER", "CHANNEL3"...
function Chat.Use(key)
    if key == "WHISPER" then return Chat.Whisper() end
    local id = Chat.ChannelID(key)
    if id then
        if not Chat.Channel(id) then return false end -- not in that channel
        return Chat.Open("CHANNEL", id)
    end
    if not Chat.BY_KEY[key] then return false end
    return Chat.Open(key)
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
---------------------------------------------------------------------------
local blizzardSticky = {} -- the game's own values, kept before the first change

-- All channels share one setting in the game.
function Chat.StickyKey(key)
    return Chat.ChannelID(key) and "CHANNEL" or key
end

function Chat.IsSticky(key)
    local info = ChatTypeInfo and ChatTypeInfo[Chat.StickyKey(key)]
    return info ~= nil and info.sticky == 1
end

local function WriteSticky(stickyKey, value)
    local info = ChatTypeInfo and ChatTypeInfo[stickyKey]
    if not info or (info.sticky ~= 0 and info.sticky ~= 1) then return false end
    if blizzardSticky[stickyKey] == nil then blizzardSticky[stickyKey] = info.sticky end
    if info.sticky ~= value then info.sticky = value end
    return true
end

function Chat.SetSticky(key, on)
    local stickyKey = Chat.StickyKey(key)
    local value = on and 1 or 0
    if not WriteSticky(stickyKey, value) then return end
    -- saved only while it differs from the game's own choice
    FCB.db.sticky[stickyKey] = (value ~= blizzardSticky[stickyKey]) and value or nil
end

-- At login: only the chat types the player changed.
function Chat.ApplySticky()
    for stickyKey, value in pairs(FCB.db.sticky) do
        if (value ~= 0 and value ~= 1) or not WriteSticky(stickyKey, value) then
            FCB.db.sticky[stickyKey] = nil
        end
    end
end

---------------------------------------------------------------------------
-- Key bindings (Bindings.xml; Esc > Options > Keybindings > AddOns)
---------------------------------------------------------------------------
BINDING_HEADER_FOREVERCHATBAR = "ForeverChatBar"
for _, t in ipairs(Chat.TYPES) do
    _G["BINDING_NAME_FOREVERCHATBAR_" .. t.key] = (t.key == "WHISPER") and L["Whisper (reply)"] or Chat.TypeName(t.key)
end
for i = 1, 10 do
    _G["BINDING_NAME_FOREVERCHATBAR_CHANNEL" .. i] = L["Channel %d"]:format(i)
end

function ForeverChatBar.Use(key)
    return Chat.Use(key)
end

-- for the tests
function Chat._ResetState()
    prompt, promptReplaced = nil, nil
    wipe(blizzardSticky)
end
