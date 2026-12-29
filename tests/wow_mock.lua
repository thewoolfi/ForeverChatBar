-- A small stand-in for the game API: enough of it to load ForeverChatBar and drive it.
-- Every test file starts with dofile("tests/wow_mock.lua") and gets a fresh world.
local M = {}
WOW = M

M.ADDON = "ForeverChatBar"
M.now = 100
M.timers = {}
M.frames = {}
M.events = {}       -- event -> list of frames
M.calls = {}        -- log of interesting API calls: { name, args... }
M.errors = {}

local function log(name, ...) M.calls[#M.calls + 1] = { name, ... } end
M.log = log

function M.CallCount(name)
    local n = 0
    for _, c in ipairs(M.calls) do if c[1] == name then n = n + 1 end end
    return n
end

function M.LastCall(name)
    for i = #M.calls, 1, -1 do if M.calls[i][1] == name then return M.calls[i] end end
end

---------------------------------------------------------------------------
-- Secret values: wrapped in a marked table; comparing or concatenating them errors, like the game
---------------------------------------------------------------------------
local secretMeta = {
    __eq = function() error("attempt to compare a secret value") end,
    __lt = function() error("attempt to compare a secret value") end,
    __le = function() error("attempt to compare a secret value") end,
    __concat = function() error("attempt to concatenate a secret value") end,
    __len = function() error("attempt to get length of a secret value") end,
    __index = function() error("attempt to index a secret value") end,
    __tostring = function() return "<secret>" end,
}
function M.Secret(value) return setmetatable({ value = value }, secretMeta) end
function issecretvalue(v) return type(v) == "table" and getmetatable(v) == secretMeta end

---------------------------------------------------------------------------
-- Basics
---------------------------------------------------------------------------
function GetTime() return M.now end
function GetLocale() return M.locale or "enUS" end
function geterrorhandler() return function(err) M.errors[#M.errors + 1] = err; error(err, 0) end end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strtrim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end
function strlenutf8(s) local _, n = tostring(s):gsub("[^\128-\191]", ""); return n end
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

C_AddOns = { GetAddOnMetadata = function(_, field) if field == "Version" then return "1.0.1" end end }

C_Timer = {}
function C_Timer.After(delay, fn)
    M.timers[#M.timers + 1] = { at = M.now + delay, fn = fn }
end
-- Runs every timer due within `seconds` (default: now), in time order.
function M.RunTimers(seconds)
    local untilTime = M.now + (seconds or 0)
    while true do
        local best, index
        for i, t in ipairs(M.timers) do
            if t.at <= untilTime and (not best or t.at < best.at) then best, index = t, i end
        end
        if not best then break end
        table.remove(M.timers, index)
        if best.at > M.now then M.now = best.at end
        best.fn()
    end
    M.now = untilTime
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local Region = {}
Region.__index = Region

local created = 0
local function NewRegion(kind, name, parent)
    created = created + 1
    local r = setmetatable({ kind = kind, name = name, parent = parent, shown = true, scripts = {},
        points = {}, width = 0, height = 0, scale = 1, alpha = 1, attributes = {}, level = 1, children = {},
        order = created }, Region)
    if parent then
        if parent.level then r.level = parent.level + 1 end
        parent.children[#parent.children + 1] = r
    end
    return r
end

function Region:GetName() return self.name end
function Region:GetObjectType() return self.kind end
function Region:SetScript(event, fn) self.scripts[event] = fn end
function Region:GetScript(event) return self.scripts[event] end
function Region:HookScript(event, fn)
    local old = self.scripts[event]
    self.scripts[event] = function(...) if old then old(...) end fn(...) end
end
function Region:RunScript(event, ...)
    local fn = self.scripts[event]
    if fn then return fn(self, ...) end
end
function Region:RegisterEvent(event)
    if not M.knownEvents[event] then error("unknown event " .. event) end
    M.events[event] = M.events[event] or {}
    M.events[event][#M.events[event] + 1] = self
end
function Region:UnregisterEvent() end
function Region:SetSize(w, h) self.width, self.height = w, h end
function Region:SetWidth(w) self.width = w end
function Region:SetHeight(h) self.height = h end
function Region:GetWidth() return self.width end
function Region:GetHeight() return self.height end
function Region:GetSize() return self.width, self.height end
function Region:SetPoint(point, rel, relPoint, x, y)
    if type(rel) == "number" then rel, relPoint, x, y = nil, nil, rel, relPoint end
    self.points[#self.points + 1] = { point, rel, relPoint, x or 0, y or 0 }
end
function Region:ClearAllPoints() self.points = {} end
function Region:GetParent() return self.parent end
function Region:GetPoint(i) local p = self.points[i or 1]; if p then return unpack(p) end end
function Region:GetNumPoints() return #self.points end
function Region:SetAllPoints(rel) self.points = { { "ALL", rel or self.parent } } end
function Region:IsShown() return self.shown end
function Region:IsVisible()
    local r = self
    while r do if not r.shown then return false end r = r.parent end
    return true
end
---------------------------------------------------------------------------
-- Keyboard focus, as the engine handles it: M.keyboardFocus is the input that has it (an EditBox
-- region, or M.editBox for the chat input). An EditBox takes it by itself when it appears, unless
-- SetAutoFocus(false); hiding an input drops it. A move away from the chat input is logged
-- ("ChatFocusLost"): the addon must never cause one.
---------------------------------------------------------------------------
M.keyboardFocus = nil
local function MoveFocus(to)
    local old = M.keyboardFocus
    if old == to then return end
    M.keyboardFocus = to
    if old == M.editBox then
        log("ChatFocusLost")
    elseif old and old.RunScript then
        old:RunScript("OnEditFocusLost")
    end
    if to and to.RunScript then to:RunScript("OnEditFocusGained") end
end
M.MoveFocus = MoveFocus

local function IsInside(r, ancestor)
    while type(r) == "table" and r.kind do
        if r == ancestor then return true end
        r = r.parent
    end
    return false
end

-- EditBoxes that just became visible focus themselves (autoFocus defaults to true).
local function AutoFocus(r)
    if not r:IsVisible() then return end
    if r.kind == "EditBox" and r.autoFocus ~= false then
        log("AutoFocus", r)
        MoveFocus(r)
    end
    for _, c in ipairs(r.children) do AutoFocus(c) end
end

function Region:Show()
    if not self.shown then
        self.shown = true
        self:RunScript("OnShow")
        AutoFocus(self)
    end
end
function Region:Hide()
    if self.shown then
        self.shown = false
        if IsInside(M.keyboardFocus, self) then MoveFocus(nil) end
        self:RunScript("OnHide")
    end
end
function Region:SetAutoFocus(v) self.autoFocus = v end
function Region:SetFocus() log("SetFocus", self); MoveFocus(self) end
function Region:ClearFocus() if M.keyboardFocus == self then MoveFocus(nil) end end
function Region:HasFocus() return M.keyboardFocus == self end
function Region:HighlightText(from, to) self.highlight = { from or 0, to or -1 } end
function Region:IsTextHighlighted() return self.highlight ~= nil and self.highlight[2] ~= 0 end
function GetCurrentKeyBoardFocus() return M.keyboardFocus end
M.ctrl = false
function IsControlKeyDown() return M.ctrl end
function IsMetaKeyDown() return false end
function Region:SetToplevel(v) self.toplevel = v end
function Region:Raise() log("Raise", self) end
function Region:SetFontObject(f) self.fontObject = f end
function Region:SetSpacing() end
function Region:SetJustifyH() end
function Region:SetWordWrap() end
function Region:SetTextInsets() end
function Region:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Region:SetScale(s) self.scale = s end
function Region:GetScale() return self.scale end
function Region:SetAlpha(a) self.alpha = a end
function Region:GetAlpha() return self.alpha end
function Region:SetFrameStrata(s) self.strata = s end
function Region:SetFrameLevel(l) self.level = l end
function Region:GetFrameLevel() return self.level end
function Region:SetClampedToScreen() end
function Region:SetMovable(m) self.movable = m end
function Region:SetDontSavePosition(v) self.dontSave = v end
function Region:EnableMouse() end
function Region:EnableKeyboard(on) self.keyboard = on end
function Region:SetPropagateKeyboardInput(on)
    if M.state.combat then error("SetPropagateKeyboardInput is refused to addons in combat") end
    self.propagate = on
end
function Region:SetHyperlinksEnabled(on) self.linksOff = not on end
function Region:IsMouseOver() return IsInside(M.mouseOn, self) end
function Region:SetAtlas(atlas, useSize) self.atlas = atlas; if useSize then self:SetSize(16, 16) end end
function Region:SetDesaturated(on) self.desaturated = on end
function Region:GetEffectiveScale() return 1 end
function Region:StartMoving() self.isMoving = true; log("StartMoving", self) end
function Region:StopMovingOrSizing() self.isMoving = false end
-- Position: tests set .left/.top (UIParent units / scale) to simulate a drag result
function Region:GetLeft() return self.left or (M.menuPlaced and M.Rect(self).left) end
function Region:GetTop() return self.top or (M.menuPlaced and M.Rect(self).top) end
function Region:GetBottom() return self.top and (self.top - self.height) end
function Region:GetRight() return self.left and (self.left + self.width) or (M.menuPlaced and M.Rect(self).right) end
function Region:RegisterForClicks(...) self.clicks = { ... } end
function Region:RegisterForDrag(...) self.drags = { ... } end
function Region:SetAttribute(k, v) self.attributes[k] = v end
function Region:GetAttribute(k) return self.attributes[k] end
function Region:SetBackdrop(b) self.backdrop = b end
function Region:SetBackdropColor(...) self.backdropColor = { ... } end
function Region:SetBackdropBorderColor(...) self.backdropBorder = { ... } end
-- A click on a plain frame of the addon. (A button of the bar or of its menu: W.Mouse, below.)
function Region:Click(button) self:RunScript("OnClick", button or "LeftButton") end

function Region:CreateTexture(name, layer, template, sublevel)
    local t = NewRegion("Texture", name, self)
    t.layer, t.sublevel = layer, sublevel
    return t
end
function Region:SetTexture(path) self.texture = path end
function Region:SetVertexColor(r, g, b, a) self.color = { r, g, b, a } end
function Region:SetBlendMode(m) self.blend = m end
function Region:CreateAnimationGroup()
    local ag = { playing = false, scripts = {} }
    function ag:SetLooping(l) self.looping = l end
    function ag:CreateAnimation()
        local a = {}
        function a:SetFromAlpha(v) self.from = v end
        function a:SetToAlpha(v) self.to = v end
        function a:SetDuration(v) self.duration = v end
        return a
    end
    function ag:SetScript(event, fn) self.scripts[event] = fn end
    function ag:Play() self.playing = true; self.plays = (self.plays or 0) + 1 end
    function ag:Stop() self.playing = false end
    function ag:IsPlaying() return self.playing end
    function ag:Loop() if self.scripts.OnLoop then self.scripts.OnLoop(self, "FORWARD") end end
    return ag
end

function Region:CreateFontString(name, layer, fontObject)
    local f = NewRegion("FontString", name, self)
    f.layer = layer
    f.fontObject = fontObject
    f.text = ""
    return f
end
function Region:SetFont(font, size, flags) self.font = { font, size, flags } end
function Region:SetText(text) self.text = text end
function Region:GetText() return self.text end
function Region:SetTextColor(r, g, b) self.textColor = { r, g, b } end
function Region:GetStringWidth() return strlenutf8(self.text or "") * ((self.font and self.font[2]) or 10) * 0.6 end
function Region:GetStringHeight() return (self.font and self.font[2]) or 10 end

---------------------------------------------------------------------------
-- Geometry: where a region ends up, in UIParent units, from its anchors and size (scale 1 only).
-- M.Rect(region) -> { left, bottom, right, top, width, height } or nil if it has no anchors.
---------------------------------------------------------------------------
M.screen = { width = 1920, height = 1080 }
local SHARE_X = { TOPLEFT = 0, LEFT = 0, BOTTOMLEFT = 0, TOP = 0.5, CENTER = 0.5, BOTTOM = 0.5,
    TOPRIGHT = 1, RIGHT = 1, BOTTOMRIGHT = 1 }
local SHARE_Y = { BOTTOMLEFT = 0, BOTTOM = 0, BOTTOMRIGHT = 0, LEFT = 0.5, CENTER = 0.5, RIGHT = 0.5,
    TOPLEFT = 1, TOP = 1, TOPRIGHT = 1 }

local function Extent(r, axis)
    if axis == "x" then
        if r.width == 0 and r.kind == "FontString" then return r:GetStringWidth() end
        return r.width
    end
    if r.height == 0 and r.kind == "FontString" then return r:GetStringHeight() end
    return r.height
end

-- One axis from the anchors: two anchors with different shares fix the extent too.
local function Solve(fixes, extent)
    local a, b = fixes[1], nil
    for i = 2, #fixes do
        if fixes[i].share ~= a.share then b = fixes[i] break end
    end
    if b then
        extent = (b.at - a.at) / (b.share - a.share)
    end
    local low = a.at - a.share * extent
    return low, extent
end

function M.Rect(r)
    if r == UIParent then
        return { left = 0, bottom = 0, right = M.screen.width, top = M.screen.height,
            width = M.screen.width, height = M.screen.height }
    end
    if r.fixedRect then return r.fixedRect end
    if #r.points == 0 then return nil end
    if r.points[1][1] == "ALL" then return M.Rect(r.points[1][2] or r.parent) end
    local xs, ys = {}, {}
    for _, p in ipairs(r.points) do
        local point, rel, relPoint, x, y = p[1], p[2] or r.parent, p[3] or p[1], p[4], p[5]
        local rr = assert(M.Rect(rel), "anchored to a region with no position")
        xs[#xs + 1] = { share = SHARE_X[point], at = rr.left + SHARE_X[relPoint] * rr.width + x }
        ys[#ys + 1] = { share = SHARE_Y[point], at = rr.bottom + SHARE_Y[relPoint] * rr.height + y }
    end
    local left, width = Solve(xs, Extent(r, "x"))
    local bottom, height = Solve(ys, Extent(r, "y"))
    return { left = left, bottom = bottom, right = left + width, top = bottom + height, width = width, height = height }
end

-- Fixed places for the chat frames the bar anchors to.
function M.PlaceChat()
    GeneralDockManager.fixedRect = { left = 20, bottom = 230, right = 420, top = 256, width = 400, height = 26 }
end

M.knownEvents = {}
for _, e in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED",
    "PLAYER_GUILD_UPDATE", "GUILD_ROSTER_UPDATE", "CHANNEL_UI_UPDATE", "CHAT_MSG_CHANNEL_NOTICE",
    "ZONE_CHANGED_NEW_AREA", "UPDATE_CHAT_COLOR", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_EMOTE", "CHAT_MSG_CHANNEL",
    "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER_INFORM", "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP",
    "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED",
}) do M.knownEvents[e] = true end

function CreateFrame(kind, name, parent, template)
    if template == "InlineHyperlinkFrameTemplate" and M.noLinkTemplate then
        error("Couldn't find inherited node: InlineHyperlinkFrameTemplate")
    end
    local f = NewRegion(kind, name, parent)
    f.template = template
    if template == "InlineHyperlinkFrameTemplate" then f.scripts.OnHyperlinkClick = M.GameLinkClick end
    M.frames[#M.frames + 1] = f
    if name then _G[name] = f end
    AutoFocus(f) -- a new EditBox under a visible parent takes the focus at once
    return f
end

-- Blizzard tables addons like to write into; ForeverChatBar must leave them alone
UISpecialFrames = {}
StaticPopupDialogs = {}
BACKDROP_DIALOG_32_32 = { edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border" }

function M.Fire(event, ...)
    for _, f in ipairs(M.events[event] or {}) do
        local fn = f.scripts.OnEvent
        if fn then fn(f, event, ...) end
    end
end

UIParent = CreateFrame("Frame", "UIParent")
UIParent.width, UIParent.height = M.screen.width, M.screen.height
GeneralDockManager = CreateFrame("Frame", "GeneralDockManager", UIParent)
ChatFrame1 = CreateFrame("Frame", "ChatFrame1", UIParent)

DEFAULT_CHAT_FRAME = { messages = {} }
function DEFAULT_CHAT_FRAME:AddMessage(text) self.messages[#self.messages + 1] = text end

GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
GameTooltip.lines = {}
function GameTooltip:SetOwner(owner) self.owner = owner; self.lines = {} end
function GameTooltip:GetOwner() return self.owner end
function GameTooltip:SetText(text) self.lines = { text } end
function GameTooltip:AddLine(text) self.lines[#self.lines + 1] = text end
function GameTooltip:Hide() self.owner = nil; self.shown = false end
function GameTooltip:Show() self.shown = true end
function GameTooltip_AddNormalLine(tooltip, text) tooltip.lines[#tooltip.lines + 1] = text end
function GameTooltip_SetTitle(tooltip, text) tooltip.lines = { text } end

SlashCmdList = {}

---------------------------------------------------------------------------
-- Game state the tests change
---------------------------------------------------------------------------
M.state = {
    group = false, raid = false, instanceGroup = false, leader = false, assistant = false,
    guild = false, officer = false, lockdown = false, combat = false,
    channels = { [1] = "General - Elwynn Forest", [2] = "Trade - City" },
    community = {},
    target = nil, -- { name =, player = true, friend = true }
    lastTell = nil, lastTellType = nil, lastTold = nil, lastToldType = nil,
}
local S = M.state

LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
function IsInGroup(category) if category == 2 then return S.instanceGroup end return S.group end
function IsInRaid(category) if category == 2 then return false end return S.raid end
function IsInGuild() return S.guild end
function UnitIsGroupLeader() return S.leader end
function UnitIsGroupAssistant() return S.assistant end
function IsEveryoneAssistant() return false end
C_GuildInfo = { IsGuildOfficer = function() return S.officer end, CanEditOfficerNote = function() return false end }
function UnitGUID(unit) if unit == "player" then return "Player-1-0001" end end
function UnitExists(unit) return unit == "target" and S.target ~= nil end
function UnitIsPlayer(unit) return unit == "target" and S.target ~= nil and S.target.player end
function UnitIsUnit(a, b) return a == b end
function UnitIsFriend() return S.target ~= nil and S.target.friend end
function GetUnitName(unit) return unit == "target" and S.target and S.target.name or nil end

function GetChannelName(id)
    if type(id) == "number" and S.channels[id] then
        return id, S.channels[id], 0, S.community[id] == true
    end
    return 0, nil, 0, false
end
function ListChannelByName(name) log("ListChannelByName", name) end
function LeaveChannelByName(name) log("LeaveChannelByName", name) end

C_ChatInfo = { InChatMessagingLockdown = function() return S.lockdown end }
function InCombatLockdown() return S.combat end
function BNet_GetBNetIDAccount(name) return name == "Carol#1234" and 77 or nil end
local function FontColor(r, g, b) return { GetRGB = function() return r, g, b end } end
NORMAL_FONT_COLOR, HIGHLIGHT_FONT_COLOR, DISABLED_FONT_COLOR = FontColor(1, 0.82, 0), FontColor(1, 1, 1), FontColor(0.5, 0.5, 0.5)
SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 856, IG_MAINMENU_OPTION_CHECKBOX_OFF = 857 }
function PlaySound(kit) log("PlaySound", kit) end
Constants = { ChatFrameConstants = { MaxChatChannels = 20 } }

-- the chat colours
ChatTypeInfo = {}
for key, sticky in pairs({ SAY = 1, YELL = 0, PARTY = 1, RAID = 1, RAID_WARNING = 0, INSTANCE_CHAT = 1,
    GUILD = 1, OFFICER = 1, WHISPER = 1, BN_WHISPER = 1, EMOTE = 0, CHANNEL = 1 }) do
    ChatTypeInfo[key] = { r = 0.5, g = 0.6, b = 0.7, sticky = sticky }
end
for i = 1, 20 do ChatTypeInfo["CHANNEL" .. i] = { r = 1, g = 0.75, b = 0.75 } end
ChatTypeInfo.SAY.r, ChatTypeInfo.SAY.g, ChatTypeInfo.SAY.b = 1, 1, 1
ChatTypeInfo.PARTY.r, ChatTypeInfo.PARTY.g, ChatTypeInfo.PARTY.b = 0.67, 0.67, 1

-- the game's names and slash commands for the chat types
SAY, YELL, PARTY, RAID, RAID_WARNING, INSTANCE_CHAT = "Say", "Yell", "Party", "Raid", "Raid Warning", "Instance"
GUILD, OFFICER, WHISPER, EMOTE = "Guild", "Officer", "Whisper", "Emote"
SLASH_SAY1, SLASH_YELL1, SLASH_PARTY1, SLASH_RAID1 = "/s", "/y", "/p", "/ra"
SLASH_RAID_WARNING1, SLASH_INSTANCE_CHAT1, SLASH_GUILD1, SLASH_OFFICER1 = "/rw", "/i", "/g", "/o"
SLASH_WHISPER1, SLASH_SMART_WHISPER1, SLASH_REPLY1, SLASH_EMOTE1 = "/cw", "/w", "/r", "/e"

---------------------------------------------------------------------------
-- The chat input. What addon code opens, focuses or writes on stays the addon's for the game, which
-- then refuses the player's own messages in a fight and the gamepad's buttons: so the mock refuses it
-- all, except while the game's own code runs (M.game). The input's state lives in M.input.
---------------------------------------------------------------------------
M.input = { attributes = {}, text = "", headerUpdates = 0, active = false }
local input = M.input
M.game = false
-- runs fn as the game's own code
function M.AsGame(fn, ...)
    local was = M.game
    M.game = true
    fn(...)
    M.game = was
end
local function OnlyTheGame(what)
    if not M.game then error("addon code must not do this to the chat input: " .. what, 3) end
end
local EditBoxMethods = {}
function EditBoxMethods:SetAttribute(k, v)
    if not M.game and issecretvalue(v) then error("tainted code passed a secret value to SetAttribute") end
    input.attributes[k] = v
    log("SetAttribute", k, v)
end
function EditBoxMethods:GetAttribute(k) return input.attributes[k] end
function EditBoxMethods:UpdateHeader() input.headerUpdates = input.headerUpdates + 1 end
function EditBoxMethods:GetText() return input.text end
function EditBoxMethods:SetText(t)
    if tostring(t):sub(1, 1) == "/" then OnlyTheGame("SetText with a slash command") end
    input.text = t
    log("SetText", t)
end
function EditBoxMethods:Insert(t)
    if tostring(t):sub(1, 1) == "/" then OnlyTheGame("Insert a slash command") end
    input.text = input.text .. t
    log("Insert", t)
end
function EditBoxMethods:IsShown() return input.active end
function EditBoxMethods:HasFocus() return M.keyboardFocus == M.editBox end
function EditBoxMethods:SetFocus() OnlyTheGame("SetFocus") end
function EditBoxMethods:Show() OnlyTheGame("Show") end
M.editBox = setmetatable({}, {
    __index = EditBoxMethods,
    __newindex = function(_, k) error("addon code wrote field '" .. tostring(k) .. "' on the chat input") end,
})
input.attributes.chatType, input.attributes.stickyType = "SAY", "SAY"

EventRegistry = { callbacks = {} }
function EventRegistry:RegisterCallback(event, fn, owner)
    self.callbacks[event] = self.callbacks[event] or {}
    table.insert(self.callbacks[event], function(...) fn(owner, ...) end)
end
-- the game calls the addons that asked for it, as addon code
local function Trigger(event, ...)
    local was = M.game
    M.game = false
    for _, fn in ipairs(EventRegistry.callbacks[event] or {}) do fn(...) end
    M.game = was
end

-- What the game does with a command put into its input ("/g hello"), the frame after.
local COMMANDS = {}
for _, key in ipairs({ "SAY", "YELL", "PARTY", "RAID", "RAID_WARNING", "INSTANCE_CHAT", "GUILD", "OFFICER", "EMOTE" }) do
    COMMANDS[_G["SLASH_" .. key .. "1"]] = key
end
local function Parse()
    local command, rest = input.text:match("^(/%S+)%s*(.*)$")
    if not command then return end
    local attributes, number = input.attributes, tonumber(command:match("^/(%d+)$"))
    if number and S.channels[number] then
        attributes.chatType, attributes.channelTarget, input.text = "CHANNEL", number, rest
    elseif COMMANDS[command] then
        attributes.chatType, input.text = COMMANDS[command], rest
    elseif command == SLASH_REPLY1 then
        if S.lastTell then attributes.chatType, attributes.tellTarget, input.text = S.lastTellType, S.lastTell, rest end
    elseif command == SLASH_WHISPER1 or command == SLASH_SMART_WHISPER1 then
        local name, text = rest:match("^(%S+)%s(.*)$")
        if name then attributes.chatType, attributes.tellTarget, input.text = "WHISPER", name, text end
    end
end
M.Parse = Parse -- (a test types a name after "/w " and calls it)

ChatFrameUtil = {}
function ChatFrameUtil.ChooseBoxForSend() return M.editBox end
function ChatFrameUtil.GetActiveWindow() return input.active and M.editBox or nil end
function ChatFrameUtil.ActivateChat(editBox)
    OnlyTheGame("ActivateChat")
    assert(editBox == M.editBox)
    input.active = true
    M.keyboardFocus = editBox -- (the game: editBox:SetFocus())
    log("ActivateChat")
    Trigger("ChatFrame.OnEditBoxFocusGained", editBox)
end
function ChatFrameUtil.OpenChat(text)
    OnlyTheGame("OpenChat")
    ChatFrameUtil.ActivateChat(M.editBox)
    if text then C_Timer.After(0, function() input.text = text; Parse() end) end
end
-- Enter, and what is typed then goes out: the game's own way, with its stickyType
function M.Send(text)
    if not input.active then M.AsGame(ChatFrameUtil.OpenChat) end
    if text then input.text = text end
    M.AsGame(Trigger, "ChatFrame.OnEditBoxPreSendText", M.editBox)
    local attributes = input.attributes
    log("Sent", attributes.chatType, input.text, attributes.chatType == "CHANNEL" and attributes.channelTarget or attributes.tellTarget)
    local sticky = attributes.chatType == "BN_WHISPER" and "WHISPER" or attributes.chatType
    if ChatTypeInfo[sticky].sticky == 1 then attributes.stickyType = attributes.chatType end
    M.Escape()
    M.RunTimers()
end
function M.Escape()
    input.attributes.chatType = input.attributes.stickyType
    input.text, input.active = "", false
    if M.keyboardFocus == M.editBox then M.keyboardFocus = nil end
end

-- The game's handler of a click on a link in a frame of its template.
function M.GameLinkClick(_, link, _, button)
    if button ~= "LeftButton" then error("the game's own menu for links opened: " .. link .. " " .. tostring(button)) end
    log("Link", link)
    M.AsGame(function()
        local kind, rest = link:match("^(%a+):(.*)$")
        if kind == "channel" then
            local command, target = strsplit(":", rest)
            ChatFrameUtil.OpenChat("/" .. (command == "channel" and target or command))
        elseif kind == "player" then
            ChatFrameUtil.OpenChat(SLASH_WHISPER1 .. " " .. strsplit(":", rest) .. " ")
        elseif kind == "BNplayer" then
            input.attributes.chatType, input.attributes.tellTarget = "BN_WHISPER", (strsplit(":", rest))
            ChatFrameUtil.OpenChat("")
        else
            error("unknown link " .. link)
        end
    end)
end

---------------------------------------------------------------------------
-- The mouse, as it is over a frame with links: a click on a link goes to the link alone, the frame's
-- own OnMouseDown, OnMouseUp and OnClick don't run.
---------------------------------------------------------------------------
M.mouseOn, M.mouseButtons = nil, {}
function GetMouseFoci() return { M.covered or M.mouseOn or UIParent } end
function DoesAncestryIncludeAny(ancestor, frames)
    for _, f in ipairs(frames) do if IsInside(f, ancestor) then return true end end
    return false
end
function IsMouseButtonDown(button) return M.mouseButtons[button] == true end
function GetCursorPosition() return M.cursor and M.cursor[1] or 100, M.cursor and M.cursor[2] or 300 end
function strsplit(sep, text)
    local parts = {}
    for part in (text .. sep):gmatch("(.-)%" .. sep) do parts[#parts + 1] = part end
    return unpack(parts)
end

-- The link under the mouse: the font string of the frame that has one, or nil.
function M.LinkOf(f)
    if f.linksOff or not f.scripts.OnHyperlinkClick then return nil end
    for _, r in ipairs(f.children) do
        local link = r.kind == "FontString" and r.shown and (r.text or ""):match("^|H(.-)|h")
        if link then return link end
    end
end
function M.Tick() -- a frame passes
    if M.mouseOn then M.mouseOn:RunScript("OnUpdate", 0.01) end
    M.RunTimers(0.01)
end
function M.MouseOver(f)
    M.mouseOn = f
    f:RunScript(M.LinkOf(f) and "OnHyperlinkEnter" or "OnEnter")
    M.Tick()
end
function M.MouseAway()
    local f = M.mouseOn
    M.mouseOn = nil
    if f then
        f:RunScript("OnLeave")
        f:RunScript("OnUpdate", 0.01)
    end
    M.RunTimers(0.01)
end
function M.MouseDown(button)
    M.mouseButtons[button] = true
    if button == "LeftButton" then M.LeftMouseDown() end
    M.Fire("GLOBAL_MOUSE_DOWN", button)
    M.Tick()
end
function M.MouseUp(button)
    local f = M.mouseOn
    M.mouseButtons[button] = nil
    local link = f and M.LinkOf(f)
    if link then
        f.scripts.OnHyperlinkClick(f, link, "", button)
    elseif f and button == "LeftButton" then
        f:RunScript("OnClick", button)
    end
    M.Fire("GLOBAL_MOUSE_UP", button)
    M.RunTimers(0.2)
    if M.mouseOn then M.Tick() end
end
-- The mouse goes to a frame, clicks it and goes away.
function M.Mouse(f, button)
    button = button or "LeftButton"
    M.MouseOver(f)
    M.MouseDown(button)
    M.MouseUp(button)
    M.MouseAway()
end

---------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------
M.keysOf, M.overrides, M.keysDown = {}, {}, {}
function GetBindingKey(command) return unpack(M.keysOf[command] or {}) end
function SetOverrideBinding(_, isPriority, key, command)
    if S.combat then error("SetOverrideBinding is refused to addons in combat") end
    assert(isPriority == false)
    M.overrides[key] = command
    log("SetOverrideBinding", key, command)
end
function ClearOverrideBindings()
    if S.combat then error("ClearOverrideBindings is refused to addons in combat") end
    wipe(M.overrides)
    log("ClearOverrideBindings")
end
function IsKeyDown(key) return M.keysDown[key] == true end
function IsAltKeyDown() return M.keysDown.ALT == true end
function IsShiftKeyDown() return M.keysDown.SHIFT == true end
-- A key is pressed and let go: the game's own action for it, or the addon's.
function M.Press(key)
    local plain, isLetter = key, true
    while plain:find("^%u+%-.") do
        local mod, rest = plain:match("^(%u+)%-(.+)$")
        M.keysDown[mod], plain, isLetter = true, rest, isLetter and mod == "SHIFT"
    end
    M.keysDown[plain] = true
    M.ctrl = M.keysDown.CTRL == true
    local number = plain:match("^BUTTON(%d+)$")
    if number then M.mouseButtons["Button" .. number] = true end
    local command = M.overrides[key]
    if command == "OPENCHAT" then
        M.AsGame(ChatFrameUtil.OpenChat)
    elseif command == "REPLY" then
        input.attributes.chatType, input.attributes.tellTarget = S.lastTellType, S.lastTell
        M.AsGame(ChatFrameUtil.OpenChat, "")
    elseif command == "REPLY2" then
        input.attributes.chatType, input.attributes.tellTarget = S.lastToldType, S.lastTold
        M.AsGame(ChatFrameUtil.OpenChat, "")
    else
        for action, keys in pairs(M.keysOf) do
            if tContains(keys, key) then ForeverChatBar.Use(action:match("^FOREVERCHATBAR_(.+)$")) end
        end
    end
    -- a letter key is typed too, into whatever has the keyboard by now
    if isLetter and #plain == 1 and M.keyboardFocus == M.editBox then input.text = input.text .. plain:lower() end
    wipe(M.keysDown)
    wipe(M.mouseButtons)
    M.ctrl = false
    M.RunTimers(0.2)
end

-- A left click anywhere: Blizzard's GLOBAL_MOUSE_DOWN handler takes the keyboard focus off the chat
-- input; with nothing typed the input also closes (ShouldDeactivateChatOnEditFocusLost).
function M.LeftMouseDown()
    if M.keyboardFocus == M.editBox then
        M.keyboardFocus = nil
        if input.text == "" then input.active = false end
    elseif M.keyboardFocus then
        MoveFocus(nil)
    end
end
function ChatFrameUtil.GetLastTellTarget()
    if not M.game and issecretvalue(S.lastTell) then error("attempt to compare a secret value") end -- (it compares it with "")
    return S.lastTell, S.lastTellType
end
function ChatFrameUtil.GetLastToldTarget() return S.lastTold, S.lastToldType end
function ChatFrameUtil.ResolveChannelName(name) return "Community: " .. name end

---------------------------------------------------------------------------
-- Menus. The game's own must not be opened by the addon (with the gamepad on it taints the handling
-- of its buttons); the addon's menu is read and clicked through its rows.
---------------------------------------------------------------------------
MenuUtil = setmetatable({}, { __index = function(_, k) error("the addon must not use the game's menus: MenuUtil." .. k) end })

-- A row of the open menu by its text (plain find); level 2: of the submenu.
function M.Row(text, level)
    for _, row in ipairs(M.ns.Menu.Rows(level)) do
        if row.text:GetText():find(text, 1, true) then return row end
    end
end
function M.RowEnabled(row) return row.text.textColor[1] ~= 0.5 end -- (grey: not now)
function M.Pick(text, level)
    local row = assert(M.Row(text, level), "no such row: " .. text)
    assert(M.RowEnabled(row), "picked a grey row: " .. text)
    M.Mouse(row)
end
-- The menu of a button of the bar, or of the bar's end (key: nil).
function M.OpenMenu(key)
    if key then
        M.Mouse(M.ns.Bar.Button(key), "RightButton")
    else
        M.ns.Bar.Grips()[1]:Click("RightButton")
    end
    return M.ns.Menu.Rows()
end

---------------------------------------------------------------------------
-- Esc > Options
---------------------------------------------------------------------------
M.settings = {}
Settings = { VarType = { Boolean = "boolean", String = "string", Number = "number" } }
function Settings.RegisterVerticalLayoutCategory(name)
    M.category = { name = name, controls = {} }
    return M.category
end
function Settings.RegisterProxySetting(category, variable, varType, name, default, get, set)
    local s = { variable = variable, varType = varType, name = name, default = default, get = get, set = set, notified = 0 }
    function s:GetValue() return self.get() end
    function s:SetValue(v) self.set(v) end
    function s:NotifyUpdate() self.notified = self.notified + 1 end
    M.settings[variable] = s
    return s
end
function Settings.CreateCheckbox(category, setting) category.controls[#category.controls + 1] = setting end
function Settings.CreateDropdown(category, setting, options) setting.options = options; category.controls[#category.controls + 1] = setting end
function Settings.CreateSlider(category, setting) category.controls[#category.controls + 1] = setting end
function Settings.CreateSliderOptions(min, max, step)
    return { min = min, max = max, step = step, SetLabelFormatter = function(self, _, fn) self.formatter = fn end }
end
function Settings.CreateControlTextContainer()
    local c = { data = {} }
    function c:Add(value, label) self.data[#self.data + 1] = { value = value, label = label } end
    function c:GetData() return self.data end
    return c
end
function Settings.RegisterAddOnCategory(category) M.registeredCategory = category end
function Settings.OpenToCategory() error("the options panel must not be opened from addon code") end
MinimalSliderWithSteppersMixin = { Label = { Right = 3 } }
-- the rows the addon adds to its page itself, in order
M.pageItems = {}
function CreateSettingsButtonInitializer(name, text, fn, tooltip, searchable)
    return { kind = "button", name = name, text = text, click = fn, tooltip = tooltip, searchable = searchable }
end
function CreateSettingsListSectionHeaderInitializer(name, tooltip)
    return { kind = "header", name = name, tooltip = tooltip }
end
SettingsPanel = { GetLayout = function()
    return { AddInitializer = function(_, init) M.pageItems[#M.pageItems + 1] = init end }
end }
function M.PageItem(name)
    for i, item in ipairs(M.pageItems) do
        if item.name == name then return item, i end
    end
end

---------------------------------------------------------------------------
-- Loading the addon
---------------------------------------------------------------------------
function M.TocFiles()
    local files = {}
    for raw in io.lines(M.ADDON .. ".toc") do
        local line = raw:gsub("\r", "")
        if line ~= "" and not line:find("^##") then files[#files + 1] = line end
    end
    return files
end

function M.Load(opts)
    opts = opts or {}
    M.ns = {}
    ForeverChatBarDB = opts.db
    for _, file in ipairs(M.TocFiles()) do
        local chunk = assert(loadfile(file))
        chunk(M.ADDON, M.ns)
    end
    if opts.loaded ~= false then
        M.Fire("ADDON_LOADED", M.ADDON)
        M.Fire("PLAYER_LOGIN")
        M.Fire("PLAYER_ENTERING_WORLD", true, false)
        M.RunTimers()
    end
    return M.ns
end

-- The keys of the buttons on the bar now (after pending refreshes).
function M.Keys()
    M.RunTimers()
    local list = {}
    for i, k in ipairs(M.ns.Bar.ShownKeys()) do list[i] = k end
    return table.concat(list, " ")
end

function M.Check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end

function M.Eq(actual, expected, msg)
    if actual ~= expected then
        error((msg or "values differ") .. ": expected [" .. tostring(expected) .. "], got [" .. tostring(actual) .. "]", 2)
    end
end

return M
