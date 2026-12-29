-- Sticky chat types: after a message, Enter reopens the same chat. The game's own table is never
-- written to; the player's choices are carried out on the input as a message goes out.
dofile("tests/wow_mock.lua")
local W, input = WOW, WOW.input

-- ChatTypeInfo refuses every write
local function Watch()
    for key, info in pairs(ChatTypeInfo) do
        ChatTypeInfo[key] = setmetatable({}, {
            __index = info,
            __newindex = function(_, k) error("addon code wrote ChatTypeInfo." .. key .. "." .. k) end,
        })
    end
end
Watch()

local FCB = W.Load()
local Chat = FCB.Chat
W.Keys()

-- sends a line from a button's chat; returns where Enter opens the input next
local function After(key, text)
    W.Mouse(FCB.Bar.Button(key))
    W.Send(text or "hi")
    W.AsGame(ChatFrameUtil.OpenChat)
    local at = input.attributes.chatType
    W.Escape()
    return at
end

-- as in the game while nothing was changed
W.Eq(After("SAY"), "SAY")
W.Eq(After("YELL"), "SAY", "yell isn't sticky in the game")
W.Eq(After("CHANNEL2"), "CHANNEL")
W.Eq(After("SAY"), "SAY")
W.Check(Chat.IsSticky("WHISPER") and not Chat.IsSticky("EMOTE"))

-- yell made sticky, from its menu
W.OpenMenu("YELL")
W.Check(not W.Row("Sticky").tick:IsShown(), "unticked")
W.Pick("Sticky")
W.Check(W.Row("Sticky").tick:IsShown(), "ticked, the menu stays open")
FCB.Menu.Close()
W.Eq(FCB.db.sticky.YELL, 1, "saved")
W.Eq(After("YELL"), "YELL", "Enter reopens yell")
W.Eq(After("SAY"), "SAY", "until another chat is used")

-- channels share one setting: made not sticky, the chat before them comes back
W.OpenMenu("CHANNEL1")
W.Pick("Sticky channels")
FCB.Menu.Close()
W.Eq(FCB.db.sticky.CHANNEL, 0)
W.Check(not Chat.IsSticky("CHANNEL2"), "every channel")
W.Eq(After("CHANNEL2"), "SAY")
W.Eq(W.LastCall("Sent")[2], "CHANNEL", "the message itself went to the channel")
W.Eq(After("YELL"), "YELL")
W.Eq(After("CHANNEL1"), "YELL")

-- whispers: Battle.net ones go with them
Chat.SetSticky("WHISPER", false)
WOW.state.lastTell, WOW.state.lastTellType = "Carol#1234", "BN_WHISPER"
W.Eq(After("WHISPER"), "YELL", "not kept on the person")
W.Eq(W.LastCall("Sent")[2], "BN_WHISPER")
Chat.SetSticky("WHISPER", true)
W.Eq(FCB.db.sticky.WHISPER, nil, "back to the game's own choice: nothing saved")
W.Eq(After("WHISPER"), "BN_WHISPER")

-- the input is opened again at once: the chat the player just picked is left alone
W.Mouse(FCB.Bar.Button("CHANNEL2"))
input.text = "hi"
input.attributes.stickyType = "SAY"
for _, fn in ipairs(EventRegistry.callbacks["ChatFrame.OnEditBoxPreSendText"]) do fn(W.editBox) end
input.attributes.stickyType = "CHANNEL"
W.Escape()
input.attributes.chatType = "GUILD"
W.RunTimers(0.1)
W.Eq(input.attributes.stickyType, "SAY")
W.Eq(input.attributes.chatType, "GUILD")

-- next session: bad and outdated saved values are dropped
local saved = ForeverChatBarDB
saved.sticky.SAY, saved.sticky.NOPE, saved.sticky.GUILD = 7, 0, 1
dofile("tests/wow_mock.lua")
W, input = WOW, WOW.input
Watch()
FCB = W.Load({ db = saved })
Chat = FCB.Chat
W.Check(Chat.IsSticky("YELL") and not Chat.IsSticky("CHANNEL1"), "the choices are there")
W.Eq(FCB.db.sticky.SAY, nil, "invalid value")
W.Eq(FCB.db.sticky.NOPE, nil, "unknown chat type")
W.Eq(FCB.db.sticky.GUILD, nil, "same as the game's own")

W.Eq(#W.errors, 0, "no errors reported")
print("test_sticky: ok")
