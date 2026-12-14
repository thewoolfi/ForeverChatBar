-- The options menu, the Esc > Options page and the slash command agree with each other.
dofile("tests/wow_mock.lua")
local W, S = WOW, WOW.state
local FCB = W.Load()
local Bar = FCB.Bar
W.Keys()

local function Grip()
    for _, f in ipairs(W.frames) do
        if f.parent == Bar.frame and f.drags then return f end
    end
end

-- right-click on an end opens the options
W.Eq(FCB.Get("showText"), false, "no labels by default")
FCB.Set("showText", true) -- so "Text on the buttons" can be picked below
Grip():Click("RightButton")
local menu = W.menu
W.Eq(menu.children[1].kind, "title")
local checks = {
    ["Vertical bar"] = "vertical", ["Reverse order"] = "reverse", ["Large buttons"] = "large",
    ["Show button text"] = "showText", ["Text on the buttons"] = "textOnButtons",
    ["Channel numbers on buttons"] = "channelNumbers", ["Flash on new messages"] = "flashing",
    ["Show bar background"] = "background", ["Hide all buttons"] = "hideAll", ["Lock position"] = "locked",
}
for text, key in pairs(checks) do
    local box = menu:Find(text)
    W.Check(box and box.kind == "checkbox", "checkbox " .. text)
    local before = FCB.Get(key)
    W.Eq(box:IsSelected(), before, text .. " shows the setting")
    box:Pick()
    W.Eq(FCB.Get(key), not before, text .. " toggles")
    box:Pick()
    W.Eq(FCB.Get(key), before, text .. " toggles back")
end

-- "text on the buttons" only matters while the text is shown
local onButtons = menu:Find("Text on the buttons")
W.Check(onButtons:IsEnabled())
FCB.Set("showText", false)
W.Check(not onButtons:IsEnabled(), "greyed out without text")

-- style radios
local style = menu:Find("Button style")
W.Check(style.children[1]:IsSelected(), "round selected")
style.children[2]:Pick()
W.Eq(FCB.Get("style"), "square")
style.children[1]:Pick()

-- the Buttons submenu: chat types and channels, plus hidden channels the player is not in now
FCB.db.hidden["#Foo"] = true
Grip():Click("RightButton")
local sub = W.menu:Find("Buttons")
local yell = sub:Find("Yell")
W.Check(yell:IsSelected(), "yell shown")
yell:Pick()
W.Eq(FCB.db.hidden.YELL, true)
W.Eq(W.Keys(), "SAY WHISPER EMOTE CHANNEL1 CHANNEL2")
yell:Pick()
local trade = sub:Find("2. Trade - City")
W.Check(trade, "channel listed")
trade:Pick()
W.Eq(W.Keys(), "SAY YELL WHISPER EMOTE CHANNEL1")
trade:Pick()
local foo = sub:Find("Foo (not joined)")
W.Check(foo and not foo:IsSelected(), "hidden channel the player is not in")
foo:Pick()
W.Eq(FCB.db.hidden["#Foo"], nil, "brought back")

-- "Hide this button" on a button's own menu
Bar.Button("EMOTE"):Click("RightButton")
W.menu:Find("Hide this button"):Pick()
W.Eq(W.Keys(), "SAY YELL WHISPER CHANNEL1 CHANNEL2")
Bar.SetHidden("EMOTE", false)

-- reset position from the menu
FCB.db.point = { x = 10, y = 20 }
Grip():Click("RightButton")
W.menu:Find("Reset position"):Pick()
W.Eq(FCB.db.point, nil)

-- grip tooltip says whether the bar can move
Grip():RunScript("OnEnter")
W.Check(GameTooltip.lines[2]:find("Drag"), "drag hint")
FCB.Set("locked", true)
Grip():RunScript("OnEnter")
W.Check(GameTooltip.lines[2]:find("locked"), "locked hint")
FCB.Set("locked", false)

-- Esc > Options > AddOns page
W.Check(W.registeredCategory and W.registeredCategory.name == "ForeverChatBar", "category registered")
local vertical = W.settings.FOREVERCHATBAR_VERTICAL
W.Check(vertical, "proxy setting")
W.Eq(vertical:GetValue(), false)
local notified = vertical.notified
vertical:SetValue(true)
W.Eq(FCB.Get("vertical"), true, "the page changes the setting")
W.Eq(vertical.notified, notified, "the page is not told about its own change")
FCB.Set("vertical", false)
W.Eq(vertical.notified, notified + 1, "a change from the menu refreshes the page")
W.Eq(W.settings.FOREVERCHATBAR_STYLE.options()[2].value, "square", "style choices")
local scale = W.settings.FOREVERCHATBAR_SCALE
scale:SetValue(1.25)
W.Eq(FCB.Get("scale"), 1.25)
scale:SetValue(1)
local reset = W.PageItem("Position")
W.Check(reset and reset.kind == "button" and reset.text == "Reset position", "reset button on the page")
FCB.db.point = { x = 1, y = 2 }
reset.click()
W.Eq(FCB.db.point, nil)
for key in pairs(FCB.DEFAULTS) do
    W.Check(W.settings["FOREVERCHATBAR_" .. key:upper()], "setting on the page: " .. key)
end

-- slash command
SlashCmdList.FOREVERCHATBAR("hide")
W.Keys()
W.Check(not Bar.frame:IsShown(), "/fcb hide")
SlashCmdList.FOREVERCHATBAR("show")
W.Keys()
W.Check(Bar.frame:IsShown(), "/fcb show")
SlashCmdList.FOREVERCHATBAR("lock")
W.Eq(FCB.Get("locked"), true)
SlashCmdList.FOREVERCHATBAR("  UNLOCK ")
W.Eq(FCB.Get("locked"), false)
FCB.db.point = { x = 1, y = 2 }
SlashCmdList.FOREVERCHATBAR("reset")
W.Eq(FCB.db.point, nil)
local before = W.CallCount("CreateContextMenu")
SlashCmdList.FOREVERCHATBAR("")
W.Eq(W.CallCount("CreateContextMenu"), before + 1, "/fcb opens the options menu")
W.Eq(W.LastCall("CreateContextMenu")[2], Bar.frame, "at the bar")
local printed = #DEFAULT_CHAT_FRAME.messages
SlashCmdList.FOREVERCHATBAR("help")
W.Check(#DEFAULT_CHAT_FRAME.messages > printed + 3, "help lines")

-- broken saved values are dropped, good ones kept
dofile("tests/wow_mock.lua")
W = WOW
FCB = W.Load({ db = { vertical = "yes", scale = 9, style = "hex", large = true, hidden = 5, point = { x = "a" } } })
W.Eq(FCB.Get("vertical"), false)
W.Eq(FCB.Get("scale"), 1)
W.Eq(FCB.Get("style"), "round")
W.Eq(FCB.Get("large"), true)
W.Eq(type(FCB.db.hidden), "table")
W.Eq(FCB.db.point, nil)

print("test_menu_options: ok")
