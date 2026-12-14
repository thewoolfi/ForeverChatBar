-- Where things end up on screen: the buttons stick out of a thinner background strip, the grip
-- ends sit on the strip, labels stay off the strip and inside the bar.
dofile("tests/wow_mock.lua")
local W = WOW
W.PlaceChat()
local FCB = W.Load()
local Bar = FCB.Bar
local bar = Bar.frame

local GRIP = 7 -- length of a grip end

local function Near(a, b) return math.abs(a - b) < 0.001 end
local function EqN(actual, expected, msg)
    W.Check(Near(actual, expected), (msg or "") .. ": expected " .. expected .. ", got " .. actual)
end

-- The strip along the row of buttons, for one layout.
local function CheckStrip(what)
    W.Keys()
    local vertical, size = FCB.Get("vertical"), FCB.Get("large") and 22 or 16
    local strip, overhang = Bar.StripSize(size)
    W.Check(strip < size, what .. ": the strip is thinner than the buttons")
    W.Check(overhang >= 2, what .. ": the buttons stick out by at least 2 px")
    W.Eq(strip + 2 * overhang, size, what .. ": the same overhang on both sides")

    local s = W.Rect(bar.bg)
    local f = W.Rect(bar)
    local keys = Bar.ShownKeys()
    local first, last = W.Rect(Bar.Button(keys[1])), W.Rect(Bar.Button(keys[#keys]))
    for _, key in ipairs(keys) do
        local b = W.Rect(Bar.Button(key))
        if vertical then
            EqN(s.left - b.left, overhang, what .. " " .. key .. ": sticks out on the left")
            EqN(b.right - s.right, overhang, what .. " " .. key .. ": sticks out on the right")
        else
            EqN(s.bottom - b.bottom, overhang, what .. " " .. key .. ": sticks out below")
            EqN(b.top - s.top, overhang, what .. " " .. key .. ": sticks out above")
        end
        W.Check(b.left >= f.left and b.right <= f.right and b.bottom >= f.bottom and b.top <= f.top,
            what .. " " .. key .. ": inside the bar frame (it is kept on screen)")
    end
    -- lengthwise the strip runs the whole bar, past the first and last button
    if vertical then
        EqN(s.top, f.top, what .. ": strip from the top")
        EqN(s.bottom, f.bottom, what .. ": to the bottom")
        W.Check(s.top > first.top and s.bottom < last.bottom, what .. ": past the end buttons")
    else
        EqN(s.left, f.left, what .. ": strip from the left")
        EqN(s.right, f.right, what .. ": to the right")
        W.Check(s.left < first.left and s.right > last.right, what .. ": past the end buttons")
    end
    -- the grip ends: on the strip's ends, their line centred across the strip and shorter than it
    local grips = Bar.Grips()
    for i, g in ipairs(grips) do
        local r, m = W.Rect(g), W.Rect(g.tex)
        if vertical then
            if i == 1 then EqN(r.top, s.top, what .. ": top grip at the strip's end") end
            if i == 2 then EqN(r.bottom, s.bottom, what .. ": bottom grip at the strip's end") end
            EqN((m.left + m.right) / 2, (s.left + s.right) / 2, what .. ": grip line centred")
            W.Check(m.width < strip, what .. ": grip line inside the strip")
        else
            if i == 1 then EqN(r.left, s.left, what .. ": left grip at the strip's end") end
            if i == 2 then EqN(r.right, s.right, what .. ": right grip at the strip's end") end
            EqN((m.bottom + m.top) / 2, (s.bottom + s.top) / 2, what .. ": grip line centred")
            W.Check(m.height < strip, what .. ": grip line inside the strip")
        end
        local across, along = r.height, r.width
        if vertical then across, along = r.width, r.height end
        W.Check(across >= size and along >= GRIP, what .. ": the grip is as thick as the buttons (easy to grab)")
    end
    -- labels beside the buttons stay off the strip, inside the bar
    if FCB.Get("showText") and not FCB.Get("textOnButtons") then
        for _, key in ipairs(keys) do
            local b, l = W.Rect(Bar.Button(key)), W.Rect(Bar.Button(key).label)
            if vertical then
                W.Check(l.left >= b.right, what .. " " .. key .. ": label right of the button")
                W.Check(l.right <= f.right + 0.001, what .. " " .. key .. ": label inside the bar")
            else
                W.Check(l.bottom >= b.top, what .. " " .. key .. ": label above the button")
                W.Check(l.top <= f.top + 0.001, what .. " " .. key .. ": label inside the bar")
            end
        end
    end
    return s, f
end

local s, f = CheckStrip("horizontal")
EqN(s.height, 10, "a 10 px strip for 16 px buttons")
EqN(f.height, 16, "no labels by default: the bar is as thick as the buttons")
EqN(f.bottom, 256 + 2, "the buttons sit 2 px above the chat tabs")
FCB.Set("large", true)
s = CheckStrip("large")
EqN(s.height, 14, "a 14 px strip for 22 px buttons")
FCB.Set("vertical", true)
CheckStrip("large vertical")
FCB.Set("large", false)
s = CheckStrip("vertical")
EqN(s.width, 10)
FCB.Set("showText", true)
CheckStrip("vertical, labels on the buttons")
FCB.Set("textOnButtons", false)
CheckStrip("vertical, labels beside")
FCB.Set("vertical", false)
CheckStrip("horizontal, labels above")
FCB.Set("textOnButtons", true)
FCB.Set("showText", false)
FCB.Set("style", "square")
CheckStrip("square buttons")
FCB.Set("reverse", true)
CheckStrip("reversed")

print("test_geometry: ok")
