-- How a button is drawn: its layers, where they reach, their tints, and the hover/pressed/flash looks.
dofile("tests/wow_mock.lua")
local W = WOW
W.PlaceChat()
local FCB = W.Load()
local Bar = FCB.Bar
W.Keys()

local function Near(a, b) return math.abs(a - b) < 0.001 end

local LAYERS = { -- field, texture, layer, blend
    { "shadow", "Shadow", "BACKGROUND" },
    { "fill", "Body", "ARTWORK" },
    { "glow", "Glow", "ARTWORK", "ADD" },
    { "overlay", "Overlay", "ARTWORK" },
    { "press", "Press", "ARTWORK" },
    { "highlight", "Body", "OVERLAY", "ADD" },
    { "flash", "Halo", "OVERLAY", "ADD" },
}

local function CheckButton(key, style, size)
    local b = Bar.Button(key)
    local r = W.Rect(b)
    W.Eq(r.width, size, key .. " size")
    for _, l in ipairs(LAYERS) do
        local tex = b[l[1]]
        W.Check(tex, key .. ": layer " .. l[1])
        W.Eq(tex.texture, FCB.MEDIA .. style .. "_" .. l[2], key .. ": " .. l[1] .. " texture")
        W.Eq(tex.layer, l[3], key .. ": " .. l[1] .. " draw layer")
        W.Eq(tex.blend, l[4], key .. ": " .. l[1] .. " blend mode")
        local t = W.Rect(tex)
        local margin = (l[2] == "Shadow" or l[2] == "Halo") and size * 0.3 or 0
        W.Check(Near(t.left, r.left - margin) and Near(t.right, r.right + margin)
            and Near(t.bottom, r.bottom - margin) and Near(t.top, r.top + margin),
            key .. ": " .. l[1] .. " covers the button" .. (margin > 0 and " and its margins" or ""))
    end
    -- draw order inside the button: body, light, rim and gloss, pressed shadow
    W.Check(b.fill.sublevel == nil or b.fill.sublevel < b.glow.sublevel, "glow above the body")
    W.Check(b.glow.sublevel < b.overlay.sublevel and b.overlay.sublevel < b.press.sublevel, "gloss above the glow")
    W.Eq(b.highlight.sublevel, 7, "the hover light above everything, the label too")
    W.Check(not b.press:IsShown() and not b.highlight:IsShown(), key .. ": not pressed, no mouse on it")
end

for _, style in ipairs({ { "round", "Round" }, { "square", "Square" } }) do
    FCB.Set("style", style[1])
    for _, large in ipairs({ false, true }) do
        FCB.Set("large", large)
        W.Keys()
        for _, key in ipairs(Bar.ShownKeys()) do CheckButton(key, style[2], large and 22 or 16) end
    end
end
FCB.Set("style", "round")
FCB.Set("large", false)
W.Keys()

-- tints: the chat colour on the body, the light inside and the flash glow; white light is softer
local yell, say = Bar.Button("YELL"), Bar.Button("SAY")
local r, g, b = FCB.Chat.Color("YELL")
W.Eq(yell.fill.color[1], r)
W.Eq(yell.fill.color[2], g)
W.Eq(yell.glow.color[1], r)
W.Eq(yell.flash.color[3], b)
W.Check(say.glow.color[4] < yell.glow.color[4], "less light inside a white button than a darker one")
W.Check(say.glow.color[4] > 0.3, "but still some")
W.Eq(yell.highlight.color[4], 0.25, "hover: a quarter brighter")
W.Eq(yell.shadow.color, nil, "the shadow keeps its own black")

-- pressed: darker, gloss dimmed, the inside shadow shown; back on release
W.MouseOver(yell)
W.Check(yell.highlight:IsShown(), "the mouse on it")
W.MouseDown("LeftButton")
W.Check(Near(yell.fill.color[1], r * 0.78), "pressed: darker")
W.Check(yell.press:IsShown(), "pressed: shadow inside")
W.Eq(yell.overlay:GetAlpha(), 0.7, "pressed: gloss dimmed")
W.MouseUp("LeftButton")
W.Eq(yell.fill.color[1], r, "released")
W.Check(not yell.press:IsShown(), "released: no shadow inside")
W.Eq(yell.overlay:GetAlpha(), 1)
-- a colour change while pressed keeps the pressed look until release
W.MouseDown("LeftButton")
W.Fire("UPDATE_CHAT_COLOR", "YELL", r, g, b)
W.Check(Near(yell.fill.color[1], r * 0.78), "still pressed after a colour update")
yell:Hide()
W.Check(not yell.press:IsShown() and not yell.highlight:IsShown(), "hiding releases it")
W.MouseAway()
yell:Show()
W.Eq(yell.fill.color[1], r)

-- flashing: the glow around the button pulses, then stops
W.Fire("CHAT_MSG_YELL", "hey", "Bob", "", "", "Bob", "", 0, 0, "", 0, 1, "Player-1-0002")
W.Check(yell.flashAnim:IsPlaying(), "flashing")
W.Eq(yell.flash:GetAlpha(), 0, "the glow rests invisible: the animation fades it in")
W.now = W.now + 6
yell.flashAnim:Loop()
W.Check(not yell.flashAnim:IsPlaying(), "stops after a few seconds")

print("test_look: ok")
