-- ForeverChatBar: the bar - one coloured button per chat, grip ends to move it and open the options.
local _, FCB = ...
local L, Chat = FCB.L, FCB.Chat

local Bar = {}
FCB.Bar = Bar

local PAD, GAP, GRIP = 3, 2, 7 -- space from an end to the buttons, between buttons; length of a grip end
local STRIP_SHARE = 0.6       -- the background strip: this share of the button size (the buttons stick out of it)
local HALO_MARGIN = 0.3       -- Shadow/Halo textures: this share of the button added on each side
                              -- (MARGIN in tools/make_textures.py)
local FLASH_SECONDS = 5
local WHITE = "Interface\\Buttons\\WHITE8x8"

local bar             -- the frame
local grips = {}      -- the two ends
local buttons = {}    -- key -> button (made when first needed, reused after)
local shownKeys = {}  -- keys on the bar now, in order
local playerGUID

---------------------------------------------------------------------------
-- What is on the bar
---------------------------------------------------------------------------

-- Hidden-button key for a channel: by its name's first word, so a zone channel stays hidden
-- in every zone ("General - Elwynn Forest", "General - Stormwind").
function Bar.HiddenKey(key, ch)
    if Chat.ChannelID(key) then return ch and ch.base and ("#" .. ch.base) or nil end
    return key
end

function Bar.IsHidden(hiddenKey)
    return hiddenKey ~= nil and FCB.db.hidden[hiddenKey] == true
end

function Bar.SetHidden(hiddenKey, hidden)
    if not hiddenKey then return end
    FCB.db.hidden[hiddenKey] = hidden and true or nil
    Bar.Refresh()
end

-- The buttons to show, in order: { key =, channel = } (channel: Chat.Channel() info).
function Bar.Items()
    local items = {}
    if FCB.Get("hideAll") then return items end
    for _, t in ipairs(Chat.TYPES) do
        if not Bar.IsHidden(t.key) and Chat.Available(t.key) then
            items[#items + 1] = { key = t.key }
        end
    end
    for _, ch in ipairs(Chat.Channels()) do
        local key = Chat.ChannelKey(ch.id)
        if not Bar.IsHidden(Bar.HiddenKey(key, ch)) then
            items[#items + 1] = { key = key, channel = ch }
        end
    end
    if FCB.Get("reverse") then
        local n = #items
        for i = 1, math.floor(n / 2) do items[i], items[n + 1 - i] = items[n + 1 - i], items[i] end
    end
    return items
end

function Bar.ShownKeys() return shownKeys end
function Bar.Button(key) return buttons[key] end
function Bar.Grips() return grips end

-- The background strip is thinner than the buttons and centred on them, so the buttons stick out
-- of it by the same whole number of pixels on both sides. Returns its thickness and that overhang.
function Bar.StripSize(size)
    local overhang = math.floor(size * (1 - STRIP_SHARE) / 2)
    return size - 2 * overhang, overhang
end

-- Tooltip title and colour of a button.
function Bar.Describe(key, ch)
    local id = Chat.ChannelID(key)
    if id then
        ch = ch or Chat.Channel(id)
        local text = ch and (id .. ". " .. ch.display) or L["Channel %d"]:format(id)
        return text, Chat.Color(key)
    end
    local slash = Chat.Slash(key)
    local text = Chat.TypeName(key)
    if slash then text = text .. "  |cff9d9d9d" .. slash .. "|r" end
    return text, Chat.Color(key)
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------
local function ButtonTooltip(self)
    local title, r, g, b = Bar.Describe(self.key, self.channel)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(title, r, g, b)
    local reply, _, secret = Chat.LastTell()
    if self.key == "WHISPER" and not secret then -- (a secret name is answered too, but can't be shown)
        local retell = Chat.LastTold()
        if reply then
            GameTooltip:AddLine(L["Left-click: reply to %s"]:format(reply), 1, 1, 1)
        elseif retell then
            GameTooltip:AddLine(L["Left-click: whisper %s"]:format(retell), 1, 1, 1)
        else
            GameTooltip:AddLine(L["Left-click: whisper (type a name)"], 1, 1, 1)
        end
    else
        GameTooltip:AddLine(L["Left-click: write to this chat"], 1, 1, 1)
    end
    GameTooltip:AddLine(L["Right-click: menu"], 1, 1, 1)
    GameTooltip:Show()
end

local function HideTooltip(self)
    if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
end

-- The mouse was pressed and let go on a button. A left click has opened the chat by now: it went to
-- the button's chat link (see "Link buttons" in Chat.lua).
local function OnPressed(self, mouseButton)
    HideTooltip(self)
    self.flashUntil = 0
    if mouseButton == "RightButton" then FCB.Menu.OpenButton(self) end
end

local function OnOver(self, isOver)
    self.highlight:SetShown(isOver)
    if isOver then ButtonTooltip(self) else HideTooltip(self) end
end

-- The light gathered at the bottom of the glass: weaker on light colours (white would wash out).
function Bar.GlowAlpha(r, g, b)
    local lum = 0.3 * r + 0.59 * g + 0.11 * b
    return 1 - 0.6 * lum * lum
end

-- The chat colour on the tinted layers (pressed: a little darker).
local function TintButton(b)
    local k = b.pressed and 0.78 or 1
    b.fill:SetVertexColor(b.r * k, b.g * k, b.b * k)
    b.glow:SetVertexColor(b.r, b.g, b.b, Bar.GlowAlpha(b.r, b.g, b.b) * (b.pressed and 0.85 or 1))
    b.flash:SetVertexColor(b.r, b.g, b.b)
end

-- Pressed look: darker, the gloss dimmed, a shadow along the top inside edge, the label a pixel down.
local function SetPressed(self, pressed)
    self.pressed = pressed or nil
    TintButton(self)
    self.overlay:SetAlpha(pressed and 0.7 or 1)
    self.press:SetShown(pressed)
    self.label:SetPoint(self.labelPoint, self.labelAnchor, self.labelRelPoint,
        self.labelX + (pressed and 1 or 0), self.labelY - (pressed and 1 or 0))
end

-- A button is a glass bead (or tile) in layers, from tools/make_textures.py: a soft shadow, the body
-- in the chat colour, light at its bottom (ADD), a dark rim with a white gloss on top; a shadow
-- inside while pressed, brighter under the mouse, a glow around it while flashing.
local function CreateButton(key)
    local b = Chat.CreateLinkButton(bar)
    b.key = key
    b.r, b.g, b.b = 1, 1, 1
    b.shadow = b:CreateTexture(nil, "BACKGROUND")
    b.fill = b:CreateTexture(nil, "ARTWORK")
    b.glow = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.glow:SetBlendMode("ADD")
    b.overlay = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.press = b:CreateTexture(nil, "ARTWORK", nil, 3)
    b.press:Hide()
    b.highlight = b:CreateTexture(nil, "OVERLAY", nil, 7) -- (the game's own HIGHLIGHT layer blinks over a link)
    b.highlight:SetBlendMode("ADD")
    b.highlight:SetVertexColor(1, 1, 1, 0.25)
    b.highlight:Hide()
    b.flash = b:CreateTexture(nil, "OVERLAY", nil, -1)
    b.flash:SetBlendMode("ADD")
    b.flash:SetAlpha(0)
    b.label = b:CreateFontString(nil, "OVERLAY")

    local anim = b.flash:CreateAnimationGroup()
    anim:SetLooping("BOUNCE")
    local fade = anim:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(0.85)
    fade:SetDuration(0.45)
    anim:SetScript("OnLoop", function(self)
        if GetTime() >= (b.flashUntil or 0) then self:Stop() end
    end)
    b.flashAnim = anim

    b.OnOver, b.OnPress, b.OnPressed = OnOver, SetPressed, OnPressed
    if key == "WHISPER" then -- its link follows who whispered last
        function b:OnLook() Chat.SetLink(self, Chat.ButtonLink(key)) end
    end
    b:SetScript("OnClick", function(self) Chat.Use(self.key) end) -- (a click beside the link, if there ever is one)
    b:HookScript("OnHide", function(self) self.flashAnim:Stop() end)
    buttons[key] = b
    return b
end

-- Texture file of a layer: media/Round_<layer>.tga or media/Square_<layer>.tga.
function Bar.Media(round, layer)
    return FCB.MEDIA .. (round and "Round_" or "Square_") .. layer
end

-- Shape and size (on a style or size change). Shadow and Halo reach past the button.
local function StyleButton(b, size, round)
    b:SetSize(size, size)
    Chat.FitLink(b, size, size)
    local e = size * HALO_MARGIN
    for _, layer in ipairs({ { b.shadow, "Shadow", e }, { b.fill, "Body" }, { b.glow, "Glow" },
        { b.overlay, "Overlay" }, { b.press, "Press" }, { b.highlight, "Body" }, { b.flash, "Halo", e } }) do
        local tex, name, margin = layer[1], layer[2], layer[3]
        tex:SetTexture(Bar.Media(round, name))
        tex:ClearAllPoints()
        if margin then
            tex:SetPoint("TOPLEFT", b, "TOPLEFT", -margin, margin)
            tex:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", margin, -margin)
        else
            tex:SetAllPoints(b)
        end
    end
end

-- Label text, colour and place.
local function LabelButton(b, item, size, onButton)
    local text
    if item.channel then
        text = Chat.ChannelLabel(item.channel)
    else
        text = L["ABBR_" .. item.key]
    end
    local fontSize = size >= 20 and 12 or 9
    if onButton and strlenutf8 and strlenutf8(text) >= 2 then fontSize = fontSize - 1 end
    b.label:SetFont(STANDARD_TEXT_FONT, fontSize, "OUTLINE")
    b.label:SetText(text)
    b.label:ClearAllPoints()
    if onButton then
        b.label:SetTextColor(1, 1, 1)
        b.labelPoint, b.labelAnchor, b.labelRelPoint, b.labelX, b.labelY = "CENTER", b, "CENTER", 1, 0
    else
        b.label:SetTextColor(b.r, b.g, b.b)
        if FCB.Get("vertical") then
            b.labelPoint, b.labelAnchor, b.labelRelPoint, b.labelX, b.labelY = "LEFT", b, "RIGHT", 2, 0
        else
            b.labelPoint, b.labelAnchor, b.labelRelPoint, b.labelX, b.labelY = "BOTTOM", b, "TOP", 0, 1
        end
    end
    b.label:SetPoint(b.labelPoint, b.labelAnchor, b.labelRelPoint, b.labelX, b.labelY)
    b.label:SetShown(FCB.Get("showText"))
end

local function ColorButton(b)
    b.r, b.g, b.b = Chat.Color(b.key)
    TintButton(b)
    if not (FCB.Get("showText") and FCB.Get("textOnButtons")) then
        b.label:SetTextColor(b.r, b.g, b.b)
    end
end

---------------------------------------------------------------------------
-- Position
---------------------------------------------------------------------------
local function DefaultAnchor()
    return _G.GeneralDockManager or _G.ChatFrame1Tab or _G.ChatFrame1 or UIParent
end

function Bar.ApplyPosition()
    if not bar then return end
    bar:ClearAllPoints()
    local p = FCB.db.point
    if p then
        local s = bar:GetScale()
        bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x / s, p.y / s)
    else
        local anchor = DefaultAnchor()
        if anchor == UIParent then
            bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 20, 240)
        else
            bar:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 2)
        end
    end
end

-- Saved as the top-left corner in UIParent units: it stays put when the scale changes.
function Bar.SavePosition()
    local left, top = bar:GetLeft(), bar:GetTop()
    if not (left and top) then return end
    local s = bar:GetScale()
    FCB.db.point = { x = left * s, y = top * s }
    Bar.ApplyPosition()
end

function Bar.ResetPosition()
    FCB.db.point = nil
    Bar.ApplyPosition()
end

---------------------------------------------------------------------------
-- Grip ends: drag to move, right-click for the options
---------------------------------------------------------------------------
local function GripTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("ForeverChatBar")
    if FCB.Get("locked") then
        GameTooltip:AddLine(L["The bar is locked"], 0.62, 0.62, 0.62)
    else
        GameTooltip:AddLine(L["Drag: move the bar"], 1, 1, 1)
    end
    GameTooltip:AddLine(L["Right-click: options"], 1, 1, 1)
    GameTooltip:Show()
    self.tex:SetAlpha(1)
end

local function GripLeave(self)
    HideTooltip(self)
    self.tex:SetAlpha(FCB.Get("background") and 0.6 or 0)
end

local function CreateGrip()
    local g = CreateFrame("Button", nil, bar)
    g:RegisterForClicks("RightButtonUp")
    g:RegisterForDrag("LeftButton")
    g.tex = g:CreateTexture(nil, "ARTWORK")
    g.tex:SetTexture(WHITE)
    g.tex:SetVertexColor(0.85, 0.85, 0.85)
    g:SetScript("OnClick", function(self)
        HideTooltip(self)
        FCB.Menu.OpenOptions(self)
    end)
    g:SetScript("OnDragStart", function()
        if FCB.Get("locked") then return end
        bar.moving = true
        bar:StartMoving()
    end)
    g:SetScript("OnDragStop", function()
        if not bar.moving then return end
        bar.moving = nil
        bar:StopMovingOrSizing()
        Bar.SavePosition()
    end)
    g:SetScript("OnEnter", GripTooltip)
    g:SetScript("OnLeave", GripLeave)
    return g
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
function Bar.Layout()
    if not bar then return end
    bar:SetShown(FCB.Get("shown"))
    bar:SetScale(FCB.Get("scale"))
    local vertical = FCB.Get("vertical")
    local size = FCB.Get("large") and 22 or 16
    local round = FCB.Get("style") ~= "square"
    local showText = FCB.Get("showText")
    local onButton = FCB.Get("textOnButtons")
    local outside = showText and not onButton

    local items = Bar.Items()
    local used = {}
    wipe(shownKeys)
    local labelRoom = 0
    for i, item in ipairs(items) do
        local b = buttons[item.key] or CreateButton(item.key)
        used[item.key] = true
        shownKeys[i] = item.key
        b.channel = item.channel
        b.r, b.g, b.b = Chat.Color(item.key)
        Chat.SetLink(b, Chat.ButtonLink(item.key))
        StyleButton(b, size, round)
        LabelButton(b, item, size, onButton)
        TintButton(b)
        if outside then
            local extent = vertical and b.label:GetStringWidth() or b.label:GetStringHeight()
            labelRoom = math.max(labelRoom, math.ceil(extent or 0) + 2)
        end
    end
    for key, b in pairs(buttons) do
        if not used[key] then b:Hide(); b:ClearAllPoints() end
    end

    -- The frame holds the row of buttons (and their labels, above or to the right). The buttons
    -- run along its bottom (horizontal) or left side (vertical); the background strip and the
    -- grip ends sit on the buttons' centre line, so the buttons stick out of the strip.
    local n = #items
    local length = 2 * GRIP + 2 * PAD + n * size + math.max(n - 1, 0) * GAP
    local thick = size + labelRoom
    if vertical then bar:SetSize(thick, length) else bar:SetSize(length, thick) end

    for i, item in ipairs(items) do
        local b = buttons[item.key]
        local offset = GRIP + PAD + (i - 1) * (size + GAP)
        b:ClearAllPoints()
        if vertical then
            b:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -offset)
        else
            b:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", offset, 0)
        end
        b:Show()
    end

    local strip, overhang = Bar.StripSize(size)
    bar.bg:ClearAllPoints()
    if vertical then
        bar.bg:SetPoint("TOPLEFT", bar, "TOPLEFT", overhang, 0)
        bar.bg:SetSize(strip, length)
    else
        bar.bg:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, overhang)
        bar.bg:SetSize(length, strip)
    end

    local mark = math.max(strip - 4, 2) -- the grip line across the strip
    for i, g in ipairs(grips) do
        g:ClearAllPoints()
        g.tex:ClearAllPoints()
        if vertical then
            g:SetSize(size, GRIP)
            g:SetPoint(i == 1 and "TOPLEFT" or "BOTTOMLEFT")
            g.tex:SetSize(mark, 2)
        else
            g:SetSize(GRIP, size)
            g:SetPoint(i == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT")
            g.tex:SetSize(2, mark)
        end
        g.tex:SetPoint("CENTER")
        g.tex:SetAlpha(FCB.Get("background") and 0.6 or 0)
    end

    if FCB.Get("background") then
        bar.bg:SetBackdropColor(0, 0, 0, 0.45)
        bar.bg:SetBackdropBorderColor(0, 0, 0, 0.8)
        bar.bg:Show()
    else
        bar.bg:Hide()
    end
    if not bar.moving then Bar.ApplyPosition() end -- a refresh must not yank the bar out of a drag
    Chat.UpdateKeys() -- (a key only works for a channel the player is in)
end

-- Rebuild on the next frame (many events can arrive at once).
function Bar.Refresh()
    FCB.Soon("layout", Bar.Layout)
end

function Bar.UpdateColors()
    for _, key in ipairs(shownKeys) do
        local b = buttons[key]
        if b then ColorButton(b) end
    end
end

---------------------------------------------------------------------------
-- Flashing on new messages
---------------------------------------------------------------------------
function Bar.Flash(key)
    if not FCB.Get("flashing") then return end
    local b = buttons[key]
    if not (b and b:IsShown()) then return end
    b.flashUntil = GetTime() + FLASH_SECONDS
    if not b.flashAnim:IsPlaying() then b.flashAnim:Play() end
end

local FLASH_EVENTS = {
    CHAT_MSG_SAY = "SAY",
    CHAT_MSG_YELL = "YELL",
    CHAT_MSG_PARTY = "PARTY",
    CHAT_MSG_PARTY_LEADER = "PARTY",
    CHAT_MSG_RAID = "RAID",
    CHAT_MSG_RAID_LEADER = "RAID",
    CHAT_MSG_RAID_WARNING = "RAID_WARNING",
    CHAT_MSG_INSTANCE_CHAT = "INSTANCE_CHAT",
    CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE_CHAT",
    CHAT_MSG_GUILD = "GUILD",
    CHAT_MSG_OFFICER = "OFFICER",
    CHAT_MSG_WHISPER = "WHISPER",
    CHAT_MSG_BN_WHISPER = "WHISPER",
    CHAT_MSG_EMOTE = "EMOTE",
    CHAT_MSG_CHANNEL = true, -- the button of the channel's number (8th value, never secret)
}

-- Only the event name, the channel number and the sender's GUID are read; text and names are
-- left alone (they are secret while chat is restricted).
function Bar.OnChatEvent(event, ...)
    local key = FLASH_EVENTS[event]
    if not key then return end
    local guid = select(12, ...)
    if not FCB.IsSecret(guid) and playerGUID and guid == playerGUID then return end -- our own message
    if key == true then
        local index = select(8, ...)
        if FCB.IsSecret(index) or type(index) ~= "number" then return end
        key = Chat.ChannelKey(index)
    end
    Bar.Flash(key)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
function Bar.Create()
    if bar then return bar end
    bar = CreateFrame("Frame", "ForeverChatBarFrame", UIParent)
    Bar.frame = bar
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    if bar.SetDontSavePosition then bar:SetDontSavePosition(true) end -- our own saved position only
    bar.bg = CreateFrame("Frame", nil, bar, "BackdropTemplate") -- the strip; placed by Layout
    bar.bg:SetFrameLevel(bar:GetFrameLevel())
    bar.bg:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    grips[1] = CreateGrip()
    grips[2] = CreateGrip()
    Bar.Layout()
    return bar
end

FCB.On("FCB_READY", function()
    playerGUID = UnitGUID("player")
    Bar.Create()
    -- channels can arrive several seconds after login
    C_Timer.After(3, Bar.Refresh)
    C_Timer.After(10, Bar.Refresh)
end)

for _, event in ipairs({
    "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_GUILD_UPDATE",
    "GUILD_ROSTER_UPDATE", "CHANNEL_UI_UPDATE", "CHAT_MSG_CHANNEL_NOTICE", "ZONE_CHANGED_NEW_AREA",
}) do
    FCB.On(event, function() Bar.Refresh() end)
end

FCB.On("UPDATE_CHAT_COLOR", function() Bar.UpdateColors() end)

for event in pairs(FLASH_EVENTS) do
    FCB.On(event, function(...) Bar.OnChatEvent(event, ...) end)
end

FCB.On("FCB_SETTING", function() Bar.Refresh() end)
