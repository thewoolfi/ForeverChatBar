-- Sticky chat types: the game's ChatTypeInfo is written only for what the player changed.
dofile("tests/wow_mock.lua")
local W = WOW

-- ChatTypeInfo entries become proxies that log every write
local writes = {}
local function Watch()
    for key, info in pairs(ChatTypeInfo) do
        local store = info
        ChatTypeInfo[key] = setmetatable({}, {
            __index = store,
            __newindex = function(_, k, v) writes[#writes + 1] = key .. "." .. k .. "=" .. tostring(v); store[k] = v end,
        })
    end
end
Watch()

local FCB = W.Load()
W.Eq(#writes, 0, "nothing written by default")
local Chat = FCB.Chat
W.Keys()

W.Check(Chat.IsSticky("WHISPER"), "whisper is sticky in the game")
Chat.SetSticky("WHISPER", false)
W.Eq(ChatTypeInfo.WHISPER.sticky, 0)
W.Eq(FCB.db.sticky.WHISPER, 0, "saved")
W.Eq(writes[1], "WHISPER.sticky=0")
Chat.SetSticky("WHISPER", true)
W.Eq(ChatTypeInfo.WHISPER.sticky, 1)
W.Eq(FCB.db.sticky.WHISPER, nil, "back to the game's own value: nothing saved")

-- channels share one setting
Chat.SetSticky("CHANNEL2", false)
W.Eq(ChatTypeInfo.CHANNEL.sticky, 0)
W.Eq(FCB.db.sticky.CHANNEL, 0)
W.Check(not Chat.IsSticky("CHANNEL1"), "every channel")

-- yell is not sticky in the game; making it sticky is saved
Chat.SetSticky("YELL", true)
W.Eq(FCB.db.sticky.YELL, 1)

-- from the button menu
FCB.Bar.Button("EMOTE"):Click("RightButton")
local box = W.menu:Find("Sticky")
W.Check(not box:IsSelected(), "emote is not sticky")
box:Pick()
W.Eq(ChatTypeInfo.EMOTE.sticky, 1)
FCB.Bar.Button("CHANNEL1"):Click("RightButton")
W.Check(W.menu:Find("Sticky channels"), "channels say they share it")

-- next session: only the saved choices are applied, bad values dropped
local saved = ForeverChatBarDB
saved.sticky.SAY = 7
saved.sticky.NOPE = 0
dofile("tests/wow_mock.lua")
W = WOW
writes = {}
Watch()
FCB = W.Load({ db = saved })
W.Eq(ChatTypeInfo.CHANNEL.sticky, 0)
W.Eq(ChatTypeInfo.YELL.sticky, 1)
W.Eq(ChatTypeInfo.EMOTE.sticky, 1)
W.Eq(ChatTypeInfo.SAY.sticky, 1, "invalid value ignored")
W.Eq(FCB.db.sticky.SAY, nil, "invalid value dropped")
W.Eq(FCB.db.sticky.NOPE, nil, "unknown chat type dropped")
W.Eq(#writes, 3, "three writes: channel, yell, emote")

print("test_sticky: ok")
