-- Links to the project on GitHub and to support the author: at the bottom of the bar's options menu
-- and on the options page. The game can't open a browser, so a window shows the link to copy.
dofile("tests/wow_mock.lua")
local W, input = WOW, WOW.input
local FCB = W.Load()
local Links = FCB.Links
W.Keys()

local GITHUB, SUPPORT = "https://github.com/thewoolfi/ForeverChatBar", "https://boosty.to/andrewwoolfi"
W.Eq(FCB.URL_GITHUB, GITHUB)
W.Eq(FCB.URL_SUPPORT, SUPPORT)
W.Eq(Links.Window(), nil, "the window is made on first use, not at login")

local function Grip()
    for _, f in ipairs(W.frames) do
        if f.parent == FCB.Bar.frame and f.drags then return f end
    end
end

local function Tooltip(row)
    W.MouseOver(row)
    local text = table.concat(GameTooltip.lines, "\n")
    W.MouseAway()
    return text
end

local function OptionsMenu()
    Grip():Click("RightButton")
    local rows = FCB.Menu.Rows()
    return rows[#rows - 1], rows[#rows], rows[#rows - 2]
end

-- the bar's options menu ends with the two links, after a divider
local github, support, divider = OptionsMenu()
W.Check(divider.line:IsShown() and not github.line:IsShown(), "a divider before the links")
W.Eq(github.text:GetText(), "The project on GitHub")
W.Eq(support.text:GetText(), "Support the author")
W.Check(Tooltip(github):find(GITHUB, 1, true), "the GitHub item's tooltip shows its link")
W.Check(Tooltip(support):find(SUPPORT, 1, true), "the support item's tooltip shows its link")

-- First use while the chat input has the keyboard focus (a sticky focus, a key binding...). The window
-- must not take it: neither its input focusing itself as it appears, nor a SetFocus. (Moving the focus
-- runs the chat input's own handlers inside the addon's code.)
W.keyboardFocus, input.active = W.editBox, true
github:Click()
local d = Links.Window()
W.Check(d and d:IsShown(), "the window is shown")
W.Eq(W.keyboardFocus, W.editBox, "the chat input keeps the focus")
W.Eq(W.CallCount("ChatFocusLost"), 0, "the focus never moved off the chat input")
W.Eq(W.CallCount("AutoFocus"), 0, "the window's input never focused itself")
W.Eq(d.title:GetText(), "ForeverChatBar on GitHub")
W.Check(d.body:GetText():find("Source code", 1, true), "what is there")
W.Eq(d.edit:GetText(), GITHUB)
W.Eq(d.hint:GetText(), "Click the link, then Ctrl+C to copy")
-- the player clicks the link: Blizzard's mouse-down handler unfocuses the chat input, the click
-- focuses the link (the engine does both, not the addon)
W.LeftMouseDown()
W.MoveFocus(d.edit)
W.Eq(d.hint:GetText(), "Ctrl+C to copy", "focused: the copy hint")
W.Check(d.edit:IsTextHighlighted(), "the whole link is selected")
-- a click inside the link selects all of it again
d.edit:HighlightText(0, 0)
d.edit:RunScript("OnMouseUp", "LeftButton")
W.Check(d.edit:IsTextHighlighted(), "selected again after a click inside")

-- read only: whatever is typed, the link comes back, selected
d.edit.text = "oops"
d.edit:HighlightText(0, 0)
d.edit:RunScript("OnTextChanged", true)
W.Eq(d.edit:GetText(), GITHUB, "typing doesn't change the link")
W.Check(d.edit:IsTextHighlighted(), "and it is selected again")

-- Ctrl+C: "Copied", and the window closes a moment later (C alone is just a letter)
d.edit:RunScript("OnKeyDown", "C")
W.Eq(d.hint:GetText(), "Ctrl+C to copy", "C alone")
W.ctrl = true
d.edit:RunScript("OnKeyDown", "C")
W.ctrl = false
W.Eq(d.hint:GetText(), "Copied")
W.Check(d:IsShown(), "still open for a moment")
W.RunTimers(1.5)
W.Check(not d:IsShown(), "closed after copying")
W.Eq(W.keyboardFocus, nil, "the focus left with the window")

-- nothing has the focus: the window takes it and selects the link
github, support = OptionsMenu()
support:Click()
W.Check(d:IsShown())
W.Eq(d.title:GetText(), "Support ForeverChatBar")
W.Check(d.body:GetText():find("thank you for your support", 1, true))
W.Eq(d.edit:GetText(), SUPPORT)
W.Check(d.edit:HasFocus(), "focused")
W.Check(d.edit:IsTextHighlighted(), "the link is selected")
W.Eq(d.hint:GetText(), "Ctrl+C to copy")
W.Eq(d.strata, "FULLSCREEN_DIALOG", "above the options panel")

-- the timer of an earlier copy doesn't close a window opened again
W.ctrl = true
d.edit:RunScript("OnKeyDown", "C")
W.ctrl = false
Links.Show("github")
W.Eq(d.edit:GetText(), GITHUB, "switched to the other link")
W.Eq(d.hint:GetText(), "Ctrl+C to copy", "the copied note is gone")
W.RunTimers(1.5)
W.Check(d:IsShown(), "the earlier copy's timer left it open")

-- Escape, Enter and the Close button close it
d.edit:RunScript("OnEscapePressed")
W.Check(not d:IsShown(), "Escape closes")
Links.Show("github")
d.edit:RunScript("OnEnterPressed")
W.Check(not d:IsShown(), "Enter closes")
Links.Show("github")
W.Eq(d.close:GetText(), "Close")
d.close:Click()
W.Check(not d:IsShown(), "Close closes")

-- the options page: a "Links" section with a button for each link
local header, at = W.PageItem("Links")
W.Check(header and header.kind == "header", "a Links section on the page")
local gh, ghAt = W.PageItem("The project on GitHub")
local sp, spAt = W.PageItem("Support the author")
W.Check(gh and sp and ghAt == at + 1 and spAt == at + 2, "both links right under it")
W.Eq(gh.text, "Show link")
W.Eq(sp.text, "Show link")
W.Check(gh.tooltip:find(GITHUB, 1, true) and sp.tooltip:find(SUPPORT, 1, true), "their tooltips show the links")
W.Check(gh.searchable and sp.searchable, "found by the options search")
sp.click()
W.Check(d:IsShown() and d.edit:GetText() == SUPPORT, "the support button shows its link")
gh.click()
W.Eq(d.edit:GetText(), GITHUB, "the GitHub button shows its link")

-- the layout: everything inside the border, top to bottom without overlaps
local f = W.Rect(d)
local parts = { title = d.title, body = d.body, link = d.edit, hint = d.hint, close = d.close }
for name, region in pairs(parts) do
    local r = W.Rect(region)
    W.Check(r.left >= f.left + 12 and r.right <= f.right - 12 and r.bottom >= f.bottom + 12 and r.top <= f.top - 12,
        name .. " inside the dialog border")
end
local t, b, e, h, c = W.Rect(d.title), W.Rect(d.body), W.Rect(d.edit), W.Rect(d.hint), W.Rect(d.close)
W.Check(t.bottom > b.top and b.bottom > e.top and e.bottom > h.top and h.bottom > c.top,
    "title, text, link, hint, button: top to bottom, no overlaps")
d:Hide()

-- the window is the addon's own: nothing written into Blizzard's tables
W.Eq(next(UISpecialFrames), nil, "nothing added to UISpecialFrames")
W.Eq(next(StaticPopupDialogs), nil, "no Blizzard popup")

print("test_links: ok")
