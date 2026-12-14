-- Clicking the buttons: what happens to the chat input (and what must never happen to it).
dofile("tests/wow_mock.lua")
local W, S, input = WOW, WOW.state, WOW.input
local FCB = W.Load()
local Bar = FCB.Bar
W.Keys()

local function Click(key, mouse)
    local b = Bar.Button(key)
    W.Check(b and b:IsShown(), "button " .. key .. " on the bar")
    b:Click(mouse or "LeftButton")
end

-- Say: activate the input once, set the type, refresh the header
Click("SAY")
W.Eq(W.CallCount("ActivateChat"), 1)
W.Eq(input.attributes.chatType, "SAY")
W.Eq(input.headerUpdates, 1)
-- already active: no second activation, the typed text stays
input.text = "hello there"
Click("YELL")
W.Eq(W.CallCount("ActivateChat"), 1, "an active input is not activated again")
W.Eq(input.attributes.chatType, "YELL")
W.Eq(input.text, "hello there", "typed text kept")

-- A left click anywhere takes the keyboard focus off the chat input (Blizzard does that, before the
-- button's click). With text typed the input stays open, so the button must focus it again - or
-- what the player types next goes to the key bindings.
W.Eq(W.keyboardFocus, W.editBox, "the input has the focus")
W.LeftMouseDown()
W.Check(input.active and W.keyboardFocus == nil, "text typed: still open, but unfocused")
Click("EMOTE")
W.Eq(W.CallCount("ActivateChat"), 2, "activated again to get the focus back")
W.Eq(W.keyboardFocus, W.editBox, "focused again")
W.Eq(input.attributes.chatType, "EMOTE")
W.Eq(input.text, "hello there", "typed text kept")
-- nothing typed: the click closes the input, the button opens it again
input.text = ""
W.LeftMouseDown()
W.Check(not input.active, "an empty input closes on a click elsewhere")
Click("SAY")
W.Check(input.active and W.keyboardFocus == W.editBox, "opened and focused")
W.Eq(W.CallCount("ActivateChat"), 3)

-- a channel
Click("CHANNEL2")
W.Eq(input.attributes.chatType, "CHANNEL")
W.Eq(input.attributes.channelTarget, 2)

-- whisper with nobody to answer: the "/w " prompt; another button puts the text back
input.text = "hello there"
Click("WHISPER")
W.Eq(input.text, "/w ", "prompt typed")
W.Eq(input.attributes.chatType, "CHANNEL", "chat type left to the game's own /w parsing")
Click("SAY")
W.Eq(input.text, "hello there", "text back after leaving the prompt")
W.Eq(input.attributes.chatType, "SAY")
-- a half-typed slash command is not brought back
input.text = "/inv Bo"
Click("WHISPER")
W.Eq(input.text, "/w ")
Click("SAY")
W.Eq(input.text, "", "a replaced command is not restored")
-- the player typed a name after the prompt: nothing to restore
input.text = ""
Click("WHISPER")
input.text = "" -- the game turned "/w Bob " into a whisper header
input.attributes.chatType, input.attributes.tellTarget = "WHISPER", "Bob"
Click("SAY")
W.Eq(input.text, "", "nothing restored once the prompt is used")

-- whisper: reply to the last person who whispered, else the last one whispered
S.lastTold, S.lastToldType = "Ann", "WHISPER"
Click("WHISPER")
W.Eq(input.attributes.chatType, "WHISPER")
W.Eq(input.attributes.tellTarget, "Ann", "nobody whispered us: the last one we whispered")
S.lastTell, S.lastTellType = "Bob-Realm", "WHISPER"
Click("WHISPER")
W.Eq(input.attributes.tellTarget, "Bob-Realm", "reply")
S.lastTell, S.lastTellType = "Carol#1234", "BN_WHISPER"
Click("WHISPER")
W.Eq(input.attributes.chatType, "BN_WHISPER", "Battle.net reply")
W.Eq(input.attributes.tellTarget, "Carol#1234")

-- secret names (chat restricted): never passed on; the next choice is used, else the prompt
S.lastTell = W.Secret("Bob")
Click("WHISPER")
W.Eq(input.attributes.tellTarget, "Ann", "secret reply target skipped")
S.lastTold = W.Secret("Ann")
input.text = ""
Click("WHISPER")
W.Eq(input.text, "/w ", "both secret: the prompt")
S.lastTell, S.lastTold = nil, nil
Click("SAY")

-- the whisper button's menu
Click("WHISPER", "RightButton")
local menu = W.menu
W.Check(menu:Find("Whisper"), "title")
W.Check(not menu:Find("Reply"):IsEnabled(), "nobody to reply to")
W.Check(not menu:Find("Whisper target"):IsEnabled(), "no target")
S.target = { name = "Dave", player = true, friend = true }
S.lastTell, S.lastTellType = "Bob", "WHISPER"
Click("WHISPER", "RightButton")
menu = W.menu
W.Eq(menu:Find("Reply"):IsEnabled(), true)
W.Check(menu:Find("Reply to Bob"), "names the person")
menu:Find("Whisper target"):Pick()
W.Eq(input.attributes.tellTarget, "Dave", "whisper the target")
menu:Find("Reply"):Pick()
W.Eq(input.attributes.tellTarget, "Bob")
menu:Find("New whisper"):Pick()
W.Eq(input.text, "/w ")
S.target = { name = "Orc", player = true, friend = false }
W.Eq(FCB.Chat.TargetName(), nil, "an enemy cannot be whispered")
S.target = nil
Click("SAY")

-- key bindings
W.Check(ForeverChatBar.Use("GUILD"), "a chat type")
W.Eq(input.attributes.chatType, "GUILD")
W.Check(not ForeverChatBar.Use("CHANNEL5"), "not in channel 5")
W.Eq(input.attributes.chatType, "GUILD", "nothing changed")
W.Check(ForeverChatBar.Use("CHANNEL1"))
W.Eq(input.attributes.channelTarget, 1)
W.Check(not ForeverChatBar.Use("BOGUS"), "unknown key")

-- a click stops the button's flashing
local say = Bar.Button("SAY")
W.Fire("CHAT_MSG_SAY", "hi", "Bob", "", "", "", "", 0, 0, "", 0, 1, "Player-1-0002")
W.Check(say.flashAnim:IsPlaying(), "flashing")
Click("SAY")
say.flashAnim:Loop()
W.Check(not say.flashAnim:IsPlaying(), "a click stops it")

-- tooltips
Bar.Button("WHISPER"):RunScript("OnEnter")
W.Check(GameTooltip.lines[1]:find("Whisper"), "tooltip title")
Bar.Button("WHISPER"):RunScript("OnLeave")
W.Check(not GameTooltip.owner, "tooltip hidden")

print("test_chat: ok")
