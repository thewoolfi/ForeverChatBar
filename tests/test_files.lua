-- The package itself: TOC, key bindings, translations, and the Blizzard calls the addon must not make.
dofile("tests/wow_mock.lua")
local W = WOW

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local text = f:read("*a")
    f:close()
    return text
end

-- TOC
local toc = Read("ForeverChatBar.toc")
W.Check(toc:find("## Interface: 16001", 1, true), "built for WoW Forever 1.60")
local version = toc:match("## Version: ([%d%.]+)")
W.Check(version, "TOC version")
local changelog = Read("CHANGELOG.md")
W.Check(changelog:find(version, 1, true), "CHANGELOG.md describes version " .. version)
for _, file in ipairs(W.TocFiles()) do
    W.Check(io.open(file, "rb"), "TOC lists a missing file: " .. file)
end
W.Check(toc:find("## SavedVariables: ForeverChatBarDB", 1, true))
local website, donate = toc:match("## X%-Website: (%S+)"), toc:match("## X%-Donate: (%S+)")

local sources = {}
for _, file in ipairs(W.TocFiles()) do sources[file] = Read(file) end

-- no conflict markers anywhere
for file, text in pairs(sources) do
    W.Check(not text:find("\n<<<<<<< ") and not text:find("\n>>>>>>> "), "conflict markers in " .. file)
end

-- Taint rules: the addon never uses these (see the note at the top of Chat.lua)
local forbidden = {
    -- opening or focusing the chat input, whichever way
    "ChatFrameUtil%.OpenChat", "ChatFrameUtil%.ActivateChat", "ChatFrameUtil%.ReplyTell", "ChatFrameUtil%.SendTell",
    "ChatFrameUtil%.SendBNetTell", "ChatFrameUtil%.FocusActiveWindow", "ChatFrameUtil%.InsertLink", "ChatFrame_OpenChat",
    "ChatEdit_", "editBox:SetFocus", "editBox:Show", "SetGamepadFocus", "SetItemRef",
    -- the click on a link must stay the game's own
    "\"OnHyperlinkClick\"", ":Click%(",
    -- the game's menus (with the gamepad on they taint the handling of its buttons)
    "MenuUtil", "Menu%.GetManager", "Menu%.ModifyMenu", "UIDropDownMenu",
    "hooksecurefunc", ":AddChannel%(", ":RemoveChannel%(", "AddChatWindowChannel",
    "RemoveChatWindowChannel", "OpenToCategory", "SendChatMessage", "ShowUIPanel", "JoinChannelByName",
    "JoinPermanentChannel", "editBox%.[%a_]+%s*=", "ChatTypeInfo%[[^%]]+%]%s*=",
    -- the links window is the addon's own frame: no Blizzard popup, nothing added to Blizzard's tables
    "insert%(%s*UISpecialFrames", "UISpecialFrames%s*%[", "StaticPopupDialogs%s*%[", "StaticPopup_Show",
    "LaunchURL",
}
for file, text in pairs(sources) do
    text = text:gsub("%-%-[^\n]*", "") -- (the comments may name them)
    for _, pattern in ipairs(forbidden) do
        W.Check(not text:find(pattern), file .. " uses " .. pattern)
    end
end

-- key bindings: every binding has a name and calls a key the addon knows
local FCB = W.Load()
W.Eq(website, FCB.URL_GITHUB, "## X-Website is the GitHub link")
W.Eq(donate, FCB.URL_SUPPORT, "## X-Donate is the support link")
local bindings = Read("Bindings.xml")
local count = 0
for name, code in bindings:gmatch('<Binding name="([%w_]+)"[^>]*>(.-)</Binding>') do
    count = count + 1
    W.Check(type(_G["BINDING_NAME_" .. name]) == "string", "binding name for " .. name)
    local key = code:match('^ForeverChatBar%.Use%("([%w_]+)"%)$')
    W.Check(key, "binding code " .. name)
    W.Check(FCB.Chat.BY_KEY[key] or FCB.Chat.ChannelID(key), "binding key " .. key)
    W.Eq("FOREVERCHATBAR_" .. key, name, "binding name matches its key")
    local ok = assert(loadstring("return " .. code))()
    if key == "WHISPER" then
        W.Check(not ok, "nobody to whisper")
    elseif FCB.Chat.ChannelID(key) and not WOW.state.channels[FCB.Chat.ChannelID(key)] then
        W.Check(not ok, key .. ": not in that channel")
    else
        W.Check(ok, key .. " runs")
    end
end
W.Eq(count, 20, "bindings")
W.Eq(BINDING_HEADER_FOREVERCHATBAR, "ForeverChatBar")

-- every texture the buttons use is in media/, as a 64x64 32-bit TGA the game reads; nothing else is
local usedTextures, prefix = {}, "Interface\\AddOns\\ForeverChatBar\\media\\"
for _, style in ipairs({ "round", "square" }) do
    FCB.Set("style", style)
    W.Keys()
    for _, key in ipairs(FCB.Bar.ShownKeys()) do
        local b = FCB.Bar.Button(key)
        for _, tex in ipairs({ b.shadow, b.fill, b.glow, b.overlay, b.press, b.highlight, b.flash }) do
            usedTextures[tex.texture] = true
        end
    end
end
local textures = 0
for path in pairs(usedTextures) do
    W.Eq(path:sub(1, #prefix), prefix, "texture outside media/: " .. path)
    local name = path:sub(#prefix + 1)
    local f = io.open("media/" .. name .. ".tga", "rb")
    W.Check(f, "missing media/" .. name .. ".tga")
    local h = f:read(18)
    f:close()
    W.Eq(h:byte(3), 2, name .. ": uncompressed true-colour TGA")
    W.Eq(h:byte(13) + 256 * h:byte(14), 64, name .. ": width")
    W.Eq(h:byte(15) + 256 * h:byte(16), 64, name .. ": height")
    W.Eq(h:byte(17), 32, name .. ": 32 bits per pixel")
    W.Eq(h:byte(18), 0x28, name .. ": 8 alpha bits, top-left origin")
    textures = textures + 1
end
W.Eq(textures, 12, "two styles x six layers")
local listing = io.popen("ls media")
for file in listing:lines() do
    W.Check(usedTextures[prefix .. file:gsub("%.tga$", "")], "unused file media/" .. file)
end
listing:close()

-- the Shadow/Halo textures are drawn with the margins Bar.lua anchors them with
local marginPy = Read("tools/make_textures.py"):match("\nMARGIN = ([%d%.]+)")
local marginLua = sources["Bar.lua"]:match("\nlocal HALO_MARGIN = ([%d%.]+)")
W.Check(marginPy and marginLua and tonumber(marginPy) == tonumber(marginLua),
    "texture margins differ: make_textures.py " .. tostring(marginPy) .. ", Bar.lua " .. tostring(marginLua))

-- every English text used in the code has a Russian translation
local ru = FCB.LOCALE_RU
local missing = {}
for file, text in pairs(sources) do
    if file ~= "Locale.lua" then
        for key in text:gmatch('L%["([^"]-)"%]') do
            if not ru[key] then missing[#missing + 1] = file .. ": " .. key end
        end
    end
end
-- the chat type fallbacks and labels are looked up by key
for _, t in ipairs(FCB.Chat.TYPES) do
    if not ru[t.fallback] then missing[#missing + 1] = "chat name: " .. t.fallback end
    if not ru["ABBR_" .. t.key] then missing[#missing + 1] = "label: " .. t.key end
end
W.Check(#missing == 0, "untranslated:\n  " .. table.concat(missing, "\n  "))

-- and no translation is left over from removed code
local used = {}
for file, text in pairs(sources) do
    if file ~= "Locale.lua" then
        for key in text:gmatch('L%["([^"]-)"%]') do used[key] = true end
    end
end
for _, t in ipairs(FCB.Chat.TYPES) do used[t.fallback] = true; used["ABBR_" .. t.key] = true end
local unused = {}
for key in pairs(ru) do if not used[key] then unused[#unused + 1] = key end end
table.sort(unused)
W.Check(#unused == 0, "unused translations:\n  " .. table.concat(unused, "\n  "))

-- The page texts: README.md (GitHub) and docs/curseforge.md (CurseForge) agree with the addon
local readme, curse = Read("README.md"), Read("docs/curseforge.md")
local ISSUES = FCB.URL_GITHUB .. "/issues"
local _, shown = readme:gsub("%*%*" .. version:gsub("%.", "%%.") .. "%*%*", "")
W.Eq(shown, 2, "README.md shows version " .. version .. " in both languages")
for name, text in pairs({ ["README.md"] = readme, ["docs/curseforge.md"] = curse }) do
    for _, url in ipairs({ FCB.URL_GITHUB, FCB.URL_SUPPORT, ISSUES }) do
        W.Check(text:find(url, 1, true), name .. " links to " .. url)
    end
    W.Check(text:find("\n## ", 1, true) and text:find("Возможности", 1, true), name .. ": English and Russian")
    -- every /fcb command a page mentions is one the addon knows (an unknown one prints the help)
    for cmd in text:gmatch("`/fcb (%a+)`") do
        local before = #DEFAULT_CHAT_FRAME.messages
        SlashCmdList.FOREVERCHATBAR(cmd)
        for i = before + 1, #DEFAULT_CHAT_FRAME.messages do
            W.Check(not DEFAULT_CHAT_FRAME.messages[i]:find("Commands:", 1, true), name .. ": unknown command /fcb " .. cmd)
        end
    end
end
-- README's own files (screenshots) exist; CurseForge can't reach files in the repository at all
for target in readme:gmatch("%]%(([^)]+)%)") do
    if not target:find("^https?://") and not target:find("^#") then
        W.Check(io.open(target, "rb"), "README.md links to a missing file: " .. target)
    end
end
for target in curse:gmatch("%]%(([^)]+)%)") do
    W.Check(target:find("^https://"), "docs/curseforge.md: only full https links work there, not " .. target)
end
W.Check(Read(".pkgmeta"):find("\n  %- docs\n"), "the release package leaves docs/ out")

-- the licence chosen for the repository (Apache 2.0) is the one the TOC and both halves of README name
W.Check(Read("LICENSE"):find("^%s*Apache License%s+Version 2%.0"), "LICENSE is the Apache License 2.0")
W.Eq(toc:match("## X%-License: (%S+)"), "Apache-2.0", "the TOC names the licence")
W.Check(readme:find("\nApache License 2.0.\n", 1, true) and readme:find("\nЛицензия Apache 2.0.\n", 1, true),
    "README names the licence in both languages")
W.Check(not readme:find("MIT", 1, true) and not Read("docs/publishing.md"):find("MIT", 1, true), "no other licence named")

print("test_files: ok")
