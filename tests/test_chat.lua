-- Clicking the buttons: the game opens the chat input (the click lands on a chat link), never the
-- addon - the mock refuses it to addon code. What the player had typed stays.
dofile("tests/wow_mock.lua")
local W, S, input = WOW, WOW.state, WOW.input
local FCB = W.Load()
local Bar = FCB.Bar
W.Keys()

local function Click(key, mouse)
    local b = Bar.Button(key)
    W.Check(b and b:IsShown(), "button " .. key .. " on the bar")
    W.Mouse(b, mouse)
end
local function At(chatType, target, text, msg)
    W.Check(input.active and W.keyboardFocus == W.editBox, (msg or chatType) .. ": the input is open and has the keyboard")
    W.Eq(input.attributes.chatType, chatType, msg)
    if chatType == "CHANNEL" then W.Eq(input.attributes.channelTarget, target, msg)
    elseif target then W.Eq(input.attributes.tellTarget, target, msg) end
    W.Eq(input.text, text or "", (msg or chatType) .. ": the text")
end

-- every button is covered by a link; its click script is the game's
S.group, S.guild, S.officer = true, true, true
W.Fire("GROUP_ROSTER_UPDATE")
W.Keys()
local links = { SAY = "channel:s", YELL = "channel:y", PARTY = "channel:p", GUILD = "channel:g", OFFICER = "channel:o",
    EMOTE = "channel:e", CHANNEL1 = "channel:channel:1", CHANNEL2 = "channel:channel:2", WHISPER = "channel:w " }
for key, link in pairs(links) do
    local b = Bar.Button(key)
    W.Eq(W.LinkOf(b), link, key)
    W.Eq(b:GetScript("OnHyperlinkClick"), W.GameLinkClick, key .. ": the click stays the game's")
end
Click("SAY")
At("SAY")
W.Eq(W.LastCall("Link")[2], "channel:s")
Click("GUILD")
At("GUILD")
Click("CHANNEL2")
At("CHANNEL", 2)

-- the link covers the button from end to end and never reaches past it, in both sizes
for _, large in ipairs({ false, true }) do
    FCB.Set("large", large)
    W.Keys()
    local b, size = Bar.Button("GUILD"), large and 22 or 16
    local first, second = b.linkTexts[1], b.linkTexts[2]
    local spaces = #first:GetText():match("|h( +)|h$")
    local width = spaces * first:GetStringWidth() / #first:GetText() -- (the mock's letters are all as wide)
    W.Eq(first.font[2], size, "letters as tall as the button")
    W.Eq(select(4, first:GetPoint()), 0, "from its left end")
    local offset = select(4, second:GetPoint())
    W.Check(width <= size and offset >= 0 and offset + width <= size + 0.001, "not past its right end")
    W.Check(offset + width >= size - 0.001 and offset <= width, "to its right end, without a gap")
end
FCB.Set("large", false)
W.Keys()

-- what was typed stays (the game puts the chat's command in its place, then takes it out)
for _, text in ipairs({ "hello there", "a:b", "|cffffffff|Hitem:19019|h[Thunderfury]|h|r wts", "привет" }) do
    input.text = text
    Click("YELL")
    At("YELL", nil, text)
    Click("YELL")
    At("YELL", nil, text, "the same chat again")
end
input.text = ""
Click("SAY")
At("SAY", nil, "")

-- whisper with nobody to answer: "/w " for a name; another button brings the text back
input.text = "hello there"
Click("WHISPER")
W.Eq(input.text, "/w ", "prompt")
W.Eq(input.attributes.chatType, "SAY", "the chat changes only when there is a name")
Click("SAY")
At("SAY", nil, "hello there", "after leaving the prompt")
Click("WHISPER")
input.text = "/w Bob "
W.Parse()
W.RunTimers(0.2)
At("WHISPER", "Bob", "hello there", "a name added: the text is back")
-- a half-typed slash command is not brought back
input.text = "/inv Bo"
Click("SAY")
At("SAY", nil, "", "a replaced command")
-- the input closed meanwhile: nothing is put into the next one
input.text = "secret plan"
Click("WHISPER")
W.Escape()
W.RunTimers(0.2)
Click("GUILD")
At("GUILD", nil, "", "closed in between")

-- whisper: the last person whispered; better, the one who whispered last
W.Escape()
S.lastTold, S.lastToldType = "Ann", "WHISPER"
Click("WHISPER")
At("WHISPER", "Ann", "", "nobody whispered us: the last one we whispered")
S.lastTold, S.lastToldType = "Carol#1234", "BN_WHISPER"
input.text = "hi"
Click("WHISPER")
At("BN_WHISPER", "Carol#1234", "hi", "Battle.net")
S.lastTold, S.lastToldType = "Nobody#1", "BN_WHISPER"
Click("WHISPER")
W.Eq(input.text, "/w ", "a Battle.net name the game doesn't know any more: the prompt")
S.lastTell, S.lastTellType = "Bob-Realm", "WHISPER"
Click("WHISPER")
At("WHISPER", "Bob-Realm", "hi", "reply")
S.lastTell, S.lastTellType = "Carol#1234", "BN_WHISPER"
Click("WHISPER")
At("BN_WHISPER", "Carol#1234", "hi", "Battle.net reply")

-- a secret name (chat restricted) is answered by the game itself; it never passes through the addon
S.lastTell, S.lastTellType = W.Secret("Bob"), "WHISPER"
Click("WHISPER")
W.Eq(input.attributes.tellTarget, S.lastTell, "answered")
W.Eq(W.LastCall("Link")[2], "channel:r", "by the game's /r")
Bar.Button("WHISPER"):RunScript("OnEnter")
W.Eq(#GameTooltip.lines, 3)
W.Check(GameTooltip.lines[2]:find("write to this chat"), "the tooltip doesn't show the name")
W.MouseAway()
S.lastTell, S.lastTold = nil, W.Secret("Ann")
Click("WHISPER")
W.Eq(input.text, "/w ", "a secret last target can't be linked: the prompt")
S.lastTold = nil
Click("SAY")
W.Escape()

-- the whisper button's menu
W.OpenMenu("WHISPER")
W.Check(W.Row("Whisper"), "title")
W.Check(not W.RowEnabled(W.Row("Reply")), "nobody to reply to")
W.Check(not W.RowEnabled(W.Row("Whisper target")), "no target")
W.Mouse(W.Row("Reply"))
W.Check(#FCB.Menu.Rows() > 0 and not input.active, "a grey row does nothing")
S.target = { name = "Dave", player = true, friend = true }
S.lastTell, S.lastTellType = "Bob", "WHISPER"
W.OpenMenu("WHISPER")
S.lastTell = "Eve" -- (whispers while the menu is open: the row still means the one it names)
W.Pick("Reply to Bob")
At("WHISPER", "Bob")
W.Eq(#FCB.Menu.Rows(), 0, "the menu closed")
W.OpenMenu("WHISPER")
input.text, input.active = "hi", true
W.Pick("Whisper target: Dave")
At("WHISPER", "Dave", "hi", "target")
W.OpenMenu("WHISPER")
W.Pick("New whisper")
W.Eq(input.text, "/w ")
S.target = { name = "Orc", player = true, friend = false }
W.Eq(FCB.Chat.TargetName(), nil, "an enemy cannot be whispered")
S.target, S.lastTell = nil, nil
Click("SAY")
W.Escape()

-- a right click never reaches the link (the game would open its own menu for it: the mock errors)
W.MouseOver(Bar.Button("GUILD"))
W.MouseDown("RightButton")
W.Eq(W.LinkOf(Bar.Button("GUILD")), nil, "the link is off")
W.MouseUp("RightButton")
W.Check(#FCB.Menu.Rows() > 0, "our menu")
W.Eq(W.LinkOf(Bar.Button("GUILD")), "channel:g", "and on again")
W.MouseAway()
FCB.Menu.Close()
-- a quick right click, down and up before the next frame
W.MouseOver(Bar.Button("GUILD"))
W.mouseButtons.RightButton = true
W.Fire("GLOBAL_MOUSE_DOWN", "RightButton")
W.MouseUp("RightButton") -- (the mock errors if the click finds a link)
W.Check(#FCB.Menu.Rows() > 0, "our menu")
W.MouseAway()
FCB.Menu.Close()
-- a whisper that comes between the press and the release doesn't change the link under the mouse
W.MouseOver(Bar.Button("WHISPER"))
W.Eq(W.LinkOf(Bar.Button("WHISPER")), "channel:w ")
W.MouseDown("LeftButton")
S.lastTell, S.lastTellType = "Zed", "WHISPER"
W.Tick()
W.Eq(W.LinkOf(Bar.Button("WHISPER")), "channel:w ", "the same link until the click is done")
W.MouseUp("LeftButton")
W.Tick()
W.Eq(W.LinkOf(Bar.Button("WHISPER")), "channel:r", "then the new one")
W.MouseAway()
S.lastTell = nil
W.Escape()
-- pressed on the button, let go beside it: no menu, and the link is back
W.MouseOver(Bar.Button("GUILD"))
W.MouseDown("RightButton")
W.MouseAway()
W.MouseUp("RightButton")
W.Eq(#FCB.Menu.Rows(), 0)
W.Eq(W.LinkOf(Bar.Button("GUILD")), "channel:g")

-- the look follows the mouse: brighter while over it, pressed while a button is down
local guild = Bar.Button("GUILD")
W.Check(not guild.highlight:IsShown())
W.MouseOver(guild)
W.Check(guild.highlight:IsShown() and GameTooltip.owner == guild, "highlight and tooltip")
W.MouseDown("LeftButton")
W.Check(guild.press:IsShown(), "pressed")
W.MouseUp("LeftButton")
W.Check(not guild.press:IsShown() and not GameTooltip.owner, "let go; the tooltip is out of the way")
W.MouseAway()
W.Check(not guild.highlight:IsShown(), "dark again")
-- another window over the bar: the button lets go after a moment, a right click there opens nothing
W.MouseOver(guild)
W.covered = CreateFrame("Frame", nil, UIParent)
W.MouseDown("RightButton")
W.MouseUp("RightButton")
W.Eq(#FCB.Menu.Rows(), 0, "the click was for the other window")
for _ = 1, 30 do W.Tick() end
W.Check(not guild.highlight:IsShown() and not GameTooltip.owner, "let go")
W.covered = nil
W.MouseAway()

-- a click stops the button's flashing
W.Escape()
local say = Bar.Button("SAY")
W.Fire("CHAT_MSG_SAY", "hi", "Bob", "", "", "", "", 0, 0, "", 0, 1, "Player-1-0002")
W.Check(say.flashAnim:IsPlaying(), "flashing")
Click("SAY")
say.flashAnim:Loop()
W.Check(not say.flashAnim:IsPlaying(), "a click stops it")
W.Escape()

-- the game without its link template (a patch): a click points the input at the chat, Enter opens it
dofile("tests/wow_mock.lua")
W, S, input = WOW, WOW.state, WOW.input
W.noLinkTemplate = true
FCB = W.Load()
Bar = FCB.Bar
W.Keys()
W.Eq(W.LinkOf(Bar.Button("YELL")), nil, "no link")
local said = #DEFAULT_CHAT_FRAME.messages
Click("YELL")
W.Check(not input.active, "the addon doesn't open the input, whatever happens")
W.Eq(input.attributes.chatType, "YELL", "it points it")
W.Eq(#DEFAULT_CHAT_FRAME.messages, said + 1)
W.Check(DEFAULT_CHAT_FRAME.messages[said + 1]:find("Press Enter to write to this chat: Yell", 1, true), "and says so")
W.AsGame(ChatFrameUtil.OpenChat)
input.text = "typed"
Click("CHANNEL2")
W.Eq(input.attributes.chatType .. input.attributes.channelTarget .. input.text, "CHANNEL2typed", "an open input follows at once")
W.Eq(#DEFAULT_CHAT_FRAME.messages, said + 1, "nothing to say then")
W.OpenMenu("SAY")
W.Check(#FCB.Menu.Rows() > 0, "the menus work")

W.Eq(#W.errors, 0, "no errors reported")
print("test_chat: ok")
