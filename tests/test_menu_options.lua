-- The options menu, the Esc > Options page and the slash command agree with each other.
dofile("tests/wow_mock.lua")
local W, S = WOW, WOW.state
local FCB = W.Load()
local Bar, Menu = FCB.Bar, FCB.Menu
W.Keys()
W.menuPlaced = true -- (rows have places on the screen)

local function Grip() return Bar.Grips()[1] end
local function Ticked(row) return row.tick:IsShown() end

-- right-click on an end opens the options
W.Eq(FCB.Get("showText"), false, "no labels by default")
FCB.Set("showText", true) -- so "Text on the buttons" can be picked below
local rows = W.OpenMenu()
W.Eq(rows[1].text:GetText(), "ForeverChatBar", "title")
local checks = {
    ["Vertical bar"] = "vertical", ["Reverse order"] = "reverse", ["Large buttons"] = "large",
    ["Show button text"] = "showText", ["Text on the buttons"] = "textOnButtons",
    ["Channel numbers on buttons"] = "channelNumbers", ["Flash on new messages"] = "flashing",
    ["Show bar background"] = "background", ["Hide all buttons"] = "hideAll", ["Lock position"] = "locked",
}
for text, key in pairs(checks) do
    W.Check(W.Row(text) and W.Row(text).box:IsShown(), "checkbox " .. text)
    local before = FCB.Get(key)
    W.Eq(Ticked(W.Row(text)), before, text .. " shows the setting")
    W.Pick(text)
    W.Eq(FCB.Get(key), not before, text .. " toggles")
    W.Eq(Ticked(W.Row(text)), not before, text .. ": the menu stays and shows it")
    W.Pick(text)
    W.Eq(FCB.Get(key), before, text .. " toggles back")
end

-- "text on the buttons" only matters while the text is shown
W.Check(W.RowEnabled(W.Row("Text on the buttons")))
W.Pick("Show button text")
W.Check(not W.RowEnabled(W.Row("Text on the buttons")), "greyed out without text")
W.Mouse(W.Row("Text on the buttons"))
W.Eq(FCB.Get("textOnButtons"), true, "a grey row does nothing")

-- a tooltip where the text isn't enough; it goes with the mouse and with the menu
W.MouseOver(W.Row("Channel numbers on buttons"))
W.Check(GameTooltip.owner == W.Row("Channel numbers on buttons") and GameTooltip.lines[2]:find("first letter"), "tooltip")
W.MouseOver(W.Row("Vertical bar"))
W.Row("Channel numbers on buttons"):RunScript("OnLeave")
W.Check(not GameTooltip.owner, "gone with the mouse")
W.MouseOver(W.Row("Channel numbers on buttons"))
Menu.Close()
W.Check(not GameTooltip.owner, "gone with the menu")
W.mouseOn = nil

-- submenus open beside their row; another row closes them
W.OpenMenu()
W.MouseOver(W.Row("Button style"))
W.Check(W.Row("Button style").arrow:IsShown(), "an arrow says there is more")
W.Eq(#Menu.Rows(2), 2)
W.Check(Ticked(W.Row("Round", 2)) and not Ticked(W.Row("Square", 2)), "round selected")
W.Pick("Square", 2)
W.Eq(FCB.Get("style"), "square")
W.Check(Ticked(W.Row("Square", 2)) and not Ticked(W.Row("Round", 2)), "square selected")
W.Pick("Round", 2)
W.MouseOver(W.Row("Vertical bar"))
W.Eq(#Menu.Rows(2), 0, "closed by another row")
W.Check(#Menu.Rows() > 0, "the menu itself stays")

-- the Buttons submenu: chat types and channels, plus hidden channels the player is not in now
FCB.db.hidden["#Foo"] = true
W.OpenMenu()
W.MouseOver(W.Row("Buttons"))
W.Check(Ticked(W.Row("Yell", 2)), "yell shown")
W.Pick("Yell", 2)
W.Eq(FCB.db.hidden.YELL, true)
W.Eq(W.Keys(), "SAY WHISPER EMOTE CHANNEL1 CHANNEL2")
W.Pick("Yell", 2)
W.Check(W.Row("2. Trade - City", 2), "channel listed")
W.Pick("2. Trade - City", 2)
W.Eq(W.Keys(), "SAY YELL WHISPER EMOTE CHANNEL1")
W.Pick("2. Trade - City", 2)
W.Check(not Ticked(W.Row("Foo (not joined)", 2)), "hidden channel the player is not in")
W.Pick("Foo (not joined)", 2)
W.Eq(FCB.db.hidden["#Foo"], nil, "brought back")

-- the panels hold their rows, one under the other; near the screen's edges they turn the other way
local function Inside(level)
    local panel = Menu.Rows(level)[1].panel
    local p, last = W.Rect(panel), nil
    for _, row in ipairs(Menu.Rows(level)) do
        local r = W.Rect(row)
        W.Check(r.left >= p.left and r.right <= p.right and r.top <= p.top and r.bottom >= p.bottom, "row inside its panel")
        W.Check(not last or math.abs(last - r.top) < 0.001, "rows one under the other")
        W.Check(row.text:GetStringWidth() + 16 <= r.width, "room for the text")
        last = r.bottom
    end
    return p
end
for _, at in ipairs({ { 100, 900 }, { 100, 20 }, { 1900, 900 }, { 1900, 20 } }) do
    W.cursor = at
    W.OpenMenu()
    W.MouseOver(W.Row("Buttons"))
    local main, sub = Inside(1), Inside(2)
    W.Check(main.bottom >= 0 or at[2] > 500, "opens upwards near the bottom")
    W.Check(sub.right <= 1920 or main.right > 1920, "the submenu turns left at the right edge")
    W.Check(sub.left >= main.right - 16 or sub.right <= main.left + 16, "beside the menu, not over it")
end
W.cursor = nil

-- a click elsewhere closes the menu; one on it doesn't; Esc closes it and stays out of the game's way
W.OpenMenu()
W.mouseOn = Menu.Rows()[1]
W.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
W.Check(#Menu.Rows() > 0, "a click on the title")
W.mouseOn = nil
W.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
W.Eq(#Menu.Rows(), 0, "a click elsewhere")
W.OpenMenu()
local panel = Menu.Rows()[1].panel
W.Check(panel.keyboard and panel.propagate, "listens, and lets the keys through")
panel:RunScript("OnKeyDown", "W")
W.Check(panel.propagate and #Menu.Rows() > 0, "other keys")
panel:RunScript("OnKeyDown", "ESCAPE")
W.Check(#Menu.Rows() == 0 and not panel.propagate, "Esc closes the menu, and only that")
W.OpenMenu()
W.Check(panel.propagate, "the next time the keys pass again")
Menu.Close()
S.combat = true -- (the game doesn't let addons say which keys pass: the menu doesn't listen then)
W.OpenMenu()
W.Check(#Menu.Rows() > 0 and not panel.keyboard, "in combat")
S.combat = false
Menu.Close()

-- "Hide this button" on a button's own menu
W.OpenMenu("EMOTE")
W.Pick("Hide this button")
W.Eq(#Menu.Rows(), 0, "done: closed")
W.Eq(W.Keys(), "SAY YELL WHISPER CHANNEL1 CHANNEL2")
Bar.SetHidden("EMOTE", false)

-- reset position from the menu
FCB.db.point = { x = 10, y = 20 }
W.OpenMenu()
W.Pick("Reset position")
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
SlashCmdList.FOREVERCHATBAR("")
W.Check(W.Row("Vertical bar"), "/fcb opens the options menu, with the bar hidden too")
Menu.Close()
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
local printed = #DEFAULT_CHAT_FRAME.messages
SlashCmdList.FOREVERCHATBAR("help")
W.Check(#DEFAULT_CHAT_FRAME.messages > printed + 3, "help lines")
W.Eq(#W.errors, 0, "no errors reported")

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
