-- Draws the bar as the addon lays it out (through the test mock of the game API) into an SVG,
-- for a look at a layout change without starting the game:
--   lua5.1 tools/preview.lua > /tmp/bar.svg && magick -background none /tmp/bar.svg /tmp/bar.png
-- Approximate: plain fonts, the button layers sketched as shapes - sizes and places are the addon's own.
-- For how the buttons really look (their textures, tints and blending) use tools/render_bar.py.
dofile("tests/wow_mock.lua")
local W, S = WOW, WOW.state
W.PlaceChat()

-- the game's default chat colours
local COLORS = {
    SAY = { 1, 1, 1 }, YELL = { 1, 0.25, 0.25 }, PARTY = { 0.667, 0.667, 1 }, RAID = { 1, 0.498, 0 },
    RAID_WARNING = { 1, 0.282, 0 }, INSTANCE_CHAT = { 1, 0.498, 0 }, GUILD = { 0.251, 1, 0.251 },
    OFFICER = { 0.251, 0.753, 0.251 }, WHISPER = { 1, 0.502, 1 }, EMOTE = { 1, 0.502, 0.251 },
}
for key, c in pairs(COLORS) do ChatTypeInfo[key].r, ChatTypeInfo[key].g, ChatTypeInfo[key].b = c[1], c[2], c[3] end
for i = 1, 20 do ChatTypeInfo["CHANNEL" .. i].r, ChatTypeInfo["CHANNEL" .. i].g, ChatTypeInfo["CHANNEL" .. i].b = 1, 0.753, 0.753 end
S.group, S.guild = true, true
S.channels = { [1] = "General - Elwynn Forest", [2] = "Trade - City", [4] = "LookingForGroup" }

local FCB = W.Load()
local Bar = FCB.Bar
local ZOOM = 4

local function Hex(c)
    return ("#%02x%02x%02x"):format(math.floor((c[1] or 1) * 255 + 0.5), math.floor((c[2] or 1) * 255 + 0.5),
        math.floor((c[3] or 1) * 255 + 0.5))
end

local LAYERS = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }

-- Everything drawable under the bar, in drawing order.
local function Collect()
    local list = {}
    local function Walk(r, level)
        if not r.shown then return end
        list[#list + 1] = { r = r, level = r.level or level, layer = LAYERS[r.layer] or 0, sub = r.sublevel or 0 }
        for _, c in ipairs(r.children) do Walk(c, r.level or level) end
    end
    Walk(Bar.frame, Bar.frame.level)
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        if a.layer ~= b.layer then return a.layer < b.layer end
        if a.sub ~= b.sub then return a.sub < b.sub end
        return a.r.order < b.r.order
    end)
    return list
end

local function Draw(out, ox, oy)
    -- y grows downwards in SVG, upwards in the game
    local function X(v) return v - ox end
    local function Y(v) return oy - v end
    for _, item in ipairs(Collect()) do
        local r = item.r
        local rect = W.Rect(r)
        if rect and r.kind ~= "Button" then
            local x, y, w, h = X(rect.left), Y(rect.top), rect.width, rect.height
            local c = r.color or { 1, 1, 1, 1 }
            local alpha = (c[4] or 1) * (r.alpha or 1)
            if r.backdrop then
                local bg, edge = r.backdropColor or { 0, 0, 0, 0 }, r.backdropBorder or { 0, 0, 0, 0 }
                out[#out + 1] = ('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" fill="%s" fill-opacity="%.2f" '
                    .. 'stroke="%s" stroke-opacity="%.2f" stroke-width="1"/>'):format(x + 0.5, y + 0.5, w - 1, h - 1,
                    Hex(bg), bg[4] or 1, Hex(edge), edge[4] or 1)
            elseif r.kind == "Texture" and r.layer ~= "HIGHLIGHT" and alpha > 0 then
                local tex = r.texture or ""
                local round = tex:find("\\Round_") ~= nil
                local corner = round and w / 2 or w * 0.21
                if tex:find("_Body$") then -- the bead/tile in the chat colour
                    out[#out + 1] = ('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="%.2f" fill="%s" '
                        .. 'fill-opacity="%.2f"/>'):format(x, y, w, h, corner, Hex(c), alpha)
                elseif tex:find("_Overlay$") then -- the dark rim and the gloss on top
                    local inset = w * 0.035
                    out[#out + 1] = ('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="%.2f" fill="none" '
                        .. 'stroke="#000" stroke-opacity="%.2f" stroke-width="%.2f"/>'):format(x + inset, y + inset,
                        w - 2 * inset, h - 2 * inset, math.max(corner - inset, 0), 0.68 * alpha, w * 0.07)
                    if round then
                        out[#out + 1] = ('<ellipse cx="%.2f" cy="%.2f" rx="%.2f" ry="%.2f" fill="url(#gloss)" '
                            .. 'opacity="%.2f"/>'):format(x + w / 2, y + h * 0.26, w * 0.28, h * 0.18, alpha)
                    else
                        out[#out + 1] = ('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="%.2f" '
                            .. 'fill="url(#gloss)" opacity="%.2f"/>'):format(x + w * 0.12, y + h * 0.11, w * 0.76,
                            h * 0.36, w * 0.12, alpha)
                    end
                elseif tex:find("_Glow$") or tex:find("_Shadow$") or tex:find("_Halo$") or tex:find("_Press$") then
                    -- soft light and shadows: left to tools/render_bar.py
                else
                    out[#out + 1] = ('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" fill="%s" fill-opacity="%.2f"/>')
                        :format(x, y, w, h, Hex(c), alpha)
                end
            elseif r.kind == "FontString" and (r.text or "") ~= "" then
                local tc, size = r.textColor or { 1, 1, 1 }, (r.font and r.font[2]) or 10
                out[#out + 1] = ('<text x="%.2f" y="%.2f" font-family="DejaVu Sans, sans-serif" font-weight="bold" '
                    .. 'font-size="%.1f" text-anchor="middle" dominant-baseline="central" fill="%s" stroke="#000" '
                    .. 'stroke-width="0.9" paint-order="stroke">%s</text>'):format(x + w / 2, y + h / 2, size, Hex(tc), r.text)
            end
        end
    end
end

-- The rows: settings to apply on top of the defaults, and a caption.
local ROWS = {
    { "default: 16 px round buttons, no text", {} },
    { "text on the buttons", { showText = true } },
    { "text above the buttons", { showText = true, textOnButtons = false } },
    { "large buttons", { large = true } },
    { "square buttons", { style = "square" } },
    { "no background", { background = false } },
    { "vertical, text beside", { vertical = true, showText = true, textOnButtons = false } },
}

local out, y, width = {}, 0, 0
for _, row in ipairs(ROWS) do
    for key, value in pairs(FCB.DEFAULTS) do FCB.db[key] = nil; FCB.Set(key, value) end
    for key, value in pairs(row[2]) do FCB.Set(key, value) end
    W.Keys()
    local f = W.Rect(Bar.frame)
    local margin = 8
    out[#out + 1] = ('<text x="%d" y="%.1f" font-family="DejaVu Sans, sans-serif" font-size="5" fill="#ddd">%s</text>')
        :format(margin, y + 7, row[1])
    local top = y + 12
    out[#out + 1] = ('<g transform="translate(%d %.1f)">'):format(margin, top + margin)
    Draw(out, f.left, f.top)
    out[#out + 1] = "</g>"
    y = top + margin + f.height + margin
    width = math.max(width, f.width + 2 * margin, 160)
end

io.write(('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n')
    :format(width * ZOOM, y * ZOOM, width, y))
io.write('<defs><linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1">'
    .. '<stop offset="0" stop-color="#fff" stop-opacity="0.9"/><stop offset="1" stop-color="#fff" stop-opacity="0"/>'
    .. '</linearGradient><linearGradient id="world" x1="0" y1="0" x2="1" y2="1">'
    .. '<stop offset="0" stop-color="#55634f"/><stop offset="1" stop-color="#2c333b"/></linearGradient></defs>\n')
io.write(('<rect width="%d" height="%d" fill="url(#world)"/>\n'):format(width, y))
io.write(table.concat(out, "\n"), "\n</svg>\n")
