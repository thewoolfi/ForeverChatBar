-- Restricted chat (boss encounters, keystones, PvP matches): secret values in events, channel
-- actions refused by the game.
dofile("tests/wow_mock.lua")
local W, S, input = WOW, WOW.state, WOW.input
local FCB = W.Load()
local Bar = FCB.Bar
W.Keys()

S.lockdown = true

-- chat events with secret text, names and GUIDs still flash the right button, without errors
local secret = W.Secret
W.Fire("CHAT_MSG_WHISPER", secret("psst"), secret("Bob"), "", "", secret("Bob"), "", 0, 0, "", 0, 7, secret("guid"))
W.Check(Bar.Button("WHISPER").flashAnim:IsPlaying(), "whisper flashes")
W.Fire("CHAT_MSG_CHANNEL", secret("wts"), secret("Bob"), "", "2. Trade - City", secret("Bob"), "", 2, 2, "Trade", 0, 8, secret("guid"))
W.Check(Bar.Button("CHANNEL2").flashAnim:IsPlaying(), "channel 2 flashes (its number is never secret)")
W.Check(not Bar.Button("CHANNEL1").flashAnim:IsPlaying(), "channel 1 does not")
-- our own messages do not flash (when the GUID can be read)
W.Fire("CHAT_MSG_SAY", "hi", "Me", "", "", "Me", "", 0, 0, "", 0, 9, "Player-1-0001")
W.Check(not Bar.Button("SAY").flashAnim:IsPlaying(), "own message")
-- flashing off
FCB.Set("flashing", false)
W.Fire("CHAT_MSG_YELL", "hey", "Bob", "", "", "Bob", "", 0, 0, "", 0, 10, "Player-1-0002")
W.Check(not Bar.Button("YELL").flashAnim:IsPlaying(), "flashing turned off")
FCB.Set("flashing", true)
-- a message for a hidden or missing button is ignored
W.Fire("CHAT_MSG_OFFICER", "x", "Bob", "", "", "Bob", "", 0, 0, "", 0, 11, "Player-1-0002")
W.Fire("CHAT_MSG_CHANNEL", "x", "Bob", "", "", "Bob", "", 9, 9, "", 0, 12, "Player-1-0002")

-- channel actions are greyed out, with the reason, and refused if called anyway
Bar.Button("CHANNEL2"):Click("RightButton")
local menu = W.menu
local list, leave = menu:Find("List members"), menu:Find("Leave channel")
W.Check(not list:IsEnabled() and not leave:IsEnabled(), "disabled while restricted")
W.Check(leave.tooltip, "with a tooltip saying why")
W.Check(not FCB.Chat.Leave(2), "refused")
W.Check(not FCB.Chat.ListMembers(2), "refused")
W.Eq(W.CallCount("LeaveChannelByName"), 0)
W.Eq(W.CallCount("ListChannelByName"), 0)
S.lockdown = false
Bar.Button("CHANNEL2"):Click("RightButton")
menu = W.menu
menu:Find("List members"):Pick()
W.Eq(W.LastCall("ListChannelByName")[2], "Trade - City")
menu:Find("Leave channel"):Pick()
W.Eq(W.LastCall("LeaveChannelByName")[2], "Trade - City")

-- a community channel cannot be left from here (the chat settings do that)
S.channels[3], S.community[3] = "Community:123:1", true
W.Fire("CHANNEL_UI_UPDATE")
W.Keys()
local ch = FCB.Chat.Channel(3)
W.Eq(ch.display, "Community: Community:123:1", "shown by its readable name")
Bar.Button("CHANNEL3"):Click("RightButton")
W.Check(not W.menu:Find("Leave channel"):IsEnabled(), "community channel: no leave")

-- a secret channel name: the button stays, called by its number, and cannot be hidden by name
S.channels[3], S.community[3] = secret("Raid chatter"), nil
W.Fire("CHANNEL_UI_UPDATE")
W.Eq(W.Keys(), "SAY YELL WHISPER EMOTE CHANNEL1 CHANNEL2 CHANNEL3")
W.Eq(FCB.Chat.Channel(3).display, "Channel 3")
Bar.Button("CHANNEL3"):Click("RightButton")
W.Check(not W.menu:Find("Hide this button"):IsEnabled(), "no name to hide it by")
Bar.Button("CHANNEL3"):RunScript("OnEnter")
W.Check(GameTooltip.lines[1]:find("Channel 3"), "tooltip by number")
Bar.Button("CHANNEL3"):Click()
W.Eq(input.attributes.chatType, "CHANNEL")
W.Eq(input.attributes.channelTarget, 3)

-- whisper tooltip and menu with secret names: generic texts, no errors
S.lastTell, S.lastTellType, S.lastTold = secret("Bob"), "WHISPER", secret("Ann")
Bar.Button("WHISPER"):RunScript("OnEnter")
W.Check(GameTooltip.lines[2]:find("type a name"), "no name shown")
Bar.Button("WHISPER"):Click("RightButton")
W.Check(not W.menu:Find("Reply"):IsEnabled(), "secret reply target not offered")

W.Eq(#W.errors, 0, "no errors reported")
print("test_lockdown: ok")
