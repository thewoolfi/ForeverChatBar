-- A Russian client: Russian labels and texts; two-letter labels never collide.
dofile("tests/wow_mock.lua")
local W = WOW
W.locale = "ruRU"
local FCB = W.Load()
W.state.group, W.state.guild, W.state.officer, W.state.raid, W.state.assistant = true, true, true, true, true
W.Fire("GROUP_ROSTER_UPDATE")
FCB.Set("showText", true)
W.Keys()

local Bar = FCB.Bar
W.Eq(Bar.Button("SAY").label:GetText(), "С")
W.Eq(Bar.Button("PARTY").label:GetText(), "Гр")
W.Eq(Bar.Button("GUILD").label:GetText(), "Ги")
W.Eq(Bar.Button("SAY").label.font[2], 9, "one letter: full size")
W.Eq(Bar.Button("PARTY").label.font[2], 8, "two letters on a small button: a point smaller")

-- labels are unique in both languages
for _, lang in ipairs({ "en", "ru" }) do
    local seen = {}
    for _, t in ipairs(FCB.Chat.TYPES) do
        local label = (lang == "ru") and FCB.LOCALE_RU["ABBR_" .. t.key] or rawget(FCB.L, "ABBR_" .. t.key)
        if lang == "en" then
            -- the English labels: read them from a fresh English load below
            break
        end
        W.Check(not seen[label], "label " .. label .. " used twice (" .. lang .. ")")
        seen[label] = true
    end
end

-- first letter of a Cyrillic channel name is a whole character, not a byte
W.state.channels[5] = "Торговля - Город"
W.Fire("CHANNEL_UI_UPDATE")
FCB.Set("channelNumbers", false)
W.Keys()
W.Eq(Bar.Button("CHANNEL5").label:GetText(), "Т")

Bar.Button("SAY"):RunScript("OnEnter")
W.Eq(GameTooltip.lines[2], "ЛКМ: писать в этот чат")
W.Eq(BINDING_NAME_FOREVERCHATBAR_WHISPER, "Шепот (ответ)")

-- English labels are unique too
dofile("tests/wow_mock.lua")
W = WOW
FCB = W.Load()
local seen = {}
for _, t in ipairs(FCB.Chat.TYPES) do
    local label = FCB.L["ABBR_" .. t.key]
    W.Check(#label >= 1 and not label:find("ABBR_"), "English label for " .. t.key)
    W.Check(not seen[label], "label " .. label .. " used twice (en)")
    seen[label] = true
end

print("test_locale: ok")
