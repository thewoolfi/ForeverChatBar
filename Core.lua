-- ForeverChatBar: core (saved settings, events, helpers, slash command)
local ADDON, FCB = ...
local L = FCB.L

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
FCB.VERSION = (GetMeta and GetMeta(ADDON, "Version")) or "?"
FCB.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\"
FCB.URL_GITHUB = "https://github.com/thewoolfi/ForeverChatBar"  -- also ## X-Website in the TOC
FCB.URL_SUPPORT = "https://boosty.to/andrewwoolfi"             -- also ## X-Donate in the TOC

-- Key bindings (Bindings.xml) and other addons call in through this table.
ForeverChatBar = ForeverChatBar or {}
ForeverChatBar.ns = FCB

---------------------------------------------------------------------------
-- Settings: account-wide, ForeverChatBarDB
---------------------------------------------------------------------------
FCB.DEFAULTS = {
    shown = true,          -- the bar is on screen
    vertical = false,
    reverse = false,       -- buttons in reverse order
    large = false,
    style = "round",       -- "round" | "square"
    showText = false,      -- labels at all (off: the colours and tooltips tell the buttons apart)
    textOnButtons = true,  -- labels on the buttons, or above/beside them
    channelNumbers = true, -- channel buttons show the number, or the name's first letter
    flashing = true,       -- a button flashes when its chat gets a message
    background = true,
    hideAll = false,
    locked = false,
    scale = 1,
}
FCB.STYLES = { round = true, square = true }

local function ValidValue(key, value)
    local default = FCB.DEFAULTS[key]
    if type(value) ~= type(default) then return false end
    if key == "style" then return FCB.STYLES[value] == true end
    if key == "scale" then return value >= 0.5 and value <= 2 end
    return true
end

function FCB.InitDB()
    local db = type(ForeverChatBarDB) == "table" and ForeverChatBarDB or {}
    ForeverChatBarDB = db
    for key in pairs(FCB.DEFAULTS) do
        if db[key] ~= nil and not ValidValue(key, db[key]) then db[key] = nil end
    end
    if type(db.hidden) ~= "table" then db.hidden = {} end -- button keys: "SAY", "#Trade"...
    if type(db.sticky) ~= "table" then db.sticky = {} end -- only the chat types the player changed
    if type(db.point) ~= "table" or type(db.point.x) ~= "number" or type(db.point.y) ~= "number" then
        db.point = nil                                    -- nil: above the chat window
    end
    FCB.db = db
    return db
end

function FCB.Get(key)
    local v = FCB.db and FCB.db[key]
    if v == nil then return FCB.DEFAULTS[key] end
    return v
end

function FCB.Set(key, value)
    if not ValidValue(key, value) then return end
    if FCB.Get(key) == value then return end
    if value == FCB.DEFAULTS[key] then value = nil end -- keep the saved table small
    FCB.db[key] = value
    FCB.Fire("FCB_SETTING", key, FCB.Get(key))
end

function FCB.Toggle(key)
    FCB.Set(key, not FCB.Get(key))
end

---------------------------------------------------------------------------
-- Events: game events and our own ("FCB_*") share one dispatcher
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}

function FCB.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        if not event:find("^FCB_") then
            -- an event this client doesn't know must not break the addon
            pcall(eventFrame.RegisterEvent, eventFrame, event)
        end
    end
    table.insert(handlers[event], fn)
end

function FCB.Fire(event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then geterrorhandler()(err) end
    end
end

eventFrame:SetScript("OnEvent", function(_, event, ...) FCB.Fire(event, ...) end)

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

-- Forever runs the Midnight rule set: while chat is restricted (boss encounters, keystones, PvP
-- matches) names in chat events are "secret" and addon code must not inspect them.
function FCB.IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) == true
end

-- A plain non-empty string, or nil (secret values and "" count as nothing).
function FCB.Plain(v)
    if FCB.IsSecret(v) or type(v) ~= "string" or v == "" then return nil end
    return v
end

-- True while the game restricts addon chat actions (joining/leaving channels and the like).
function FCB.InLockdown()
    local api = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if not api then return false end
    local ok, restricted = pcall(api)
    return ok and restricted == true
end

function FCB.Print(msg)
    local frame = DEFAULT_CHAT_FRAME
    if frame then frame:AddMessage("|cff33ff99ForeverChatBar|r: " .. tostring(msg)) end
end

-- Run fn on the next frame; repeated calls with one key before then collapse into one run.
local queued = {}
function FCB.Soon(key, fn)
    if queued[key] then return end
    queued[key] = true
    C_Timer.After(0, function()
        queued[key] = nil
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(err) end
    end)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
FCB.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    FCB.InitDB()
    FCB.Fire("FCB_LOADED")
end)

FCB.On("PLAYER_LOGIN", function()
    FCB.Fire("FCB_READY")
end)

---------------------------------------------------------------------------
-- Slash command: /fcb, /foreverchatbar
---------------------------------------------------------------------------
local function Help()
    FCB.Print(L["Commands:"])
    local lines = {
        { "/fcb", L["options menu"] },
        { "/fcb show | hide", L["show or hide the bar"] },
        { "/fcb lock | unlock", L["lock or unlock the bar"] },
        { "/fcb reset", L["put the bar back above the chat window"] },
    }
    for _, line in ipairs(lines) do
        FCB.Print("  |cffffd100" .. line[1] .. "|r - " .. line[2])
    end
end

function FCB.Command(msg)
    local cmd = strtrim(tostring(msg or "")):lower()
    if cmd == "" then
        FCB.Menu.OpenOptions(FCB.Bar.frame and FCB.Bar.frame:IsShown() and FCB.Bar.frame or UIParent)
    elseif cmd == "show" then
        FCB.Set("shown", true)
        FCB.Print(L["Bar shown."])
    elseif cmd == "hide" then
        FCB.Set("shown", false)
        FCB.Print(L["Bar hidden. /fcb show brings it back."])
    elseif cmd == "lock" then
        FCB.Set("locked", true)
        FCB.Print(L["Bar locked."])
    elseif cmd == "unlock" then
        FCB.Set("locked", false)
        FCB.Print(L["Bar unlocked."])
    elseif cmd == "reset" then
        FCB.Bar.ResetPosition()
        FCB.Print(L["Bar position reset."])
    else
        Help()
    end
end

SLASH_FOREVERCHATBAR1 = "/fcb"
SLASH_FOREVERCHATBAR2 = "/foreverchatbar"
SlashCmdList.FOREVERCHATBAR = function(msg) FCB.Command(msg) end
