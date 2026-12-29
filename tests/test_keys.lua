-- Keys bound to the bar's buttons: each is handed to the game's own "Open Chat" (or "Reply"), and
-- the input is pointed at the chat of the key that is down when it opens.
dofile("tests/wow_mock.lua")
local W, S, input = WOW, WOW.state, WOW.input

W.keysOf = {
    FOREVERCHATBAR_GUILD = { "ALT-G", "G" }, FOREVERCHATBAR_CHANNEL2 = { "CTRL-G", "BUTTON4" },
    FOREVERCHATBAR_CHANNEL7 = { "ALT-7" }, FOREVERCHATBAR_WHISPER = { "ALT-R" }, FOREVERCHATBAR_YELL = { "MOUSEWHEELUP" },
}
local FCB = W.Load()
W.Keys()

local function Overrides()
    W.RunTimers(0.1)
    local list = {}
    for key, command in pairs(W.overrides) do list[#list + 1] = key .. "=" .. command end
    table.sort(list)
    return table.concat(list, " ")
end
local function At(chatType, target, msg)
    W.Check(input.active and W.keyboardFocus == W.editBox, (msg or chatType) .. ": open")
    W.Eq(input.attributes.chatType, chatType, msg)
    if target then W.Eq(input.attributes[chatType == "CHANNEL" and "channelTarget" or "tellTarget"], target, msg) end
    W.Eq(input.text, "", (msg or chatType) .. ": nothing typed by the key itself")
    W.Escape()
end

-- the wheel, the channel the player isn't in and a whisper to nobody stay with the addon
W.Eq(Overrides(), "ALT-G=OPENCHAT BUTTON4=OPENCHAT CTRL-G=OPENCHAT G=OPENCHAT")

W.Press("ALT-G")
At("GUILD")
W.Press("CTRL-G")
At("CHANNEL", 2)
W.Press("BUTTON4")
At("CHANNEL", 2, "a mouse button")
W.Press("G")
At("GUILD", nil, "a plain letter")
input.active, input.text = true, "wai"
W.Press("G")
W.Eq(input.text, "wai", "its letter is not added to what was typed")
W.Escape()

-- Enter alone opens the chat as ever
W.AsGame(ChatFrameUtil.OpenChat)
At("SAY", nil, "Enter")

-- the whisper key: the game's Reply, or its "whisper again"; with nobody there is nothing to do
W.Press("ALT-R")
W.Check(not input.active, "nobody to whisper")
W.Check(DEFAULT_CHAT_FRAME.messages[#DEFAULT_CHAT_FRAME.messages]:find("Nobody to whisper yet", 1, true), "says so")
S.lastTold, S.lastToldType = "Ann", "WHISPER"
W.Fire("CHAT_MSG_WHISPER_INFORM", "hi", "Ann")
W.Check(Overrides():find("ALT-R=REPLY2", 1, true), "whom the player whispered last")
W.Press("ALT-R")
At("WHISPER", "Ann")
S.lastTell, S.lastTellType = W.Secret("Bob"), "WHISPER"
W.Fire("CHAT_MSG_WHISPER", W.Secret("psst"), W.Secret("Bob"))
W.Check(Overrides():find("ALT-R=REPLY$") or Overrides():find("ALT-R=REPLY ", 1, true), "a secret name: the game knows it")
S.lastTell = "Bob"
W.Press("ALT-R")
At("WHISPER", "Bob")

-- the wheel can't be told apart as the input opens: it points the input, and says to press Enter
W.Press("MOUSEWHEELUP")
W.Check(not input.active)
W.Eq(input.attributes.chatType, "YELL")
W.Check(DEFAULT_CHAT_FRAME.messages[#DEFAULT_CHAT_FRAME.messages]:find("Yell", 1, true), "says so")
W.AsGame(ChatFrameUtil.OpenChat)
At("YELL")

-- not in channel 7: nothing; joined: its key works
W.Press("ALT-7")
W.Check(not input.active, "not in channel 7")
W.Check(not ForeverChatBar.Use("CHANNEL7"))
S.channels[7] = "LookingForGroup"
W.Fire("CHANNEL_UI_UPDATE")
W.Check(Overrides():find("ALT-7=OPENCHAT", 1, true), "joined")
W.Press("ALT-7")
At("CHANNEL", 7)

-- in combat the game refuses new overrides: done when the fight is over
S.combat = true
W.keysOf.FOREVERCHATBAR_GUILD = { "F5" }
W.Fire("UPDATE_BINDINGS")
W.Check(Overrides():find("ALT-G=OPENCHAT", 1, true), "as it was")
W.Press("ALT-G")
At("GUILD", nil, "still works in the fight")
S.combat = false
W.Fire("PLAYER_REGEN_ENABLED")
W.Check(Overrides():find("F5=OPENCHAT", 1, true) and not Overrides():find("ALT-G", 1, true), "the new key")
W.Press("F5")
At("GUILD")

-- nothing changed: nothing is set again (setting overrides makes the game announce new bindings)
local before = W.CallCount("SetOverrideBinding")
W.Fire("UPDATE_BINDINGS")
W.Fire("CHANNEL_UI_UPDATE")
W.RunTimers(0.1)
W.Eq(W.CallCount("SetOverrideBinding"), before)

-- unbound: the keys are given back
W.keysOf = {}
W.Fire("UPDATE_BINDINGS")
W.Eq(Overrides(), "")
W.Check(not ForeverChatBar.Use("BOGUS"), "unknown key")

W.Eq(#W.errors, 0, "no errors reported")
print("test_keys: ok")
