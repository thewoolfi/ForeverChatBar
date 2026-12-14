-- The bar: which buttons it shows, in what order, its size and its position.
dofile("tests/wow_mock.lua")
local W, S = WOW, WOW.state
local FCB = W.Load()
local Bar = FCB.Bar
local bar = Bar.frame

W.Check(bar and bar:IsShown(), "the bar is made at login")
W.Eq(bar:GetName(), "ForeverChatBarFrame")
W.Check(bar.dontSave, "the game must not keep its own copy of the position")
W.Eq(W.Keys(), "SAY YELL WHISPER EMOTE CHANNEL1 CHANNEL2", "solo")

-- buttons come and go with the group and guild
S.group = true
W.Fire("GROUP_ROSTER_UPDATE")
W.Eq(W.Keys(), "SAY YELL PARTY WHISPER EMOTE CHANNEL1 CHANNEL2", "party")
S.raid = true
W.Fire("GROUP_ROSTER_UPDATE")
W.Eq(W.Keys(), "SAY YELL PARTY RAID WHISPER EMOTE CHANNEL1 CHANNEL2", "raid, no rights")
S.assistant = true
W.Fire("GROUP_ROSTER_UPDATE")
W.Eq(W.Keys(), "SAY YELL PARTY RAID RAID_WARNING WHISPER EMOTE CHANNEL1 CHANNEL2", "raid assistant")
S.group, S.raid, S.assistant, S.instanceGroup = false, false, false, true
W.Fire("GROUP_ROSTER_UPDATE")
W.Eq(W.Keys(), "SAY YELL INSTANCE_CHAT WHISPER EMOTE CHANNEL1 CHANNEL2", "dungeon finder group")
S.instanceGroup, S.guild = false, true
W.Fire("PLAYER_GUILD_UPDATE")
W.Eq(W.Keys(), "SAY YELL GUILD WHISPER EMOTE CHANNEL1 CHANNEL2", "guild")
S.officer = true
W.Fire("GUILD_ROSTER_UPDATE")
W.Eq(W.Keys(), "SAY YELL GUILD OFFICER WHISPER EMOTE CHANNEL1 CHANNEL2", "officer")
S.guild, S.officer = false, false
W.Fire("PLAYER_GUILD_UPDATE")

-- channels: joined later, left, renumbered
S.channels[4] = "LookingForGroup"
W.Fire("CHANNEL_UI_UPDATE")
W.Eq(W.Keys(), "SAY YELL WHISPER EMOTE CHANNEL1 CHANNEL2 CHANNEL4", "joined channel 4")
S.channels[4] = nil
W.Fire("CHAT_MSG_CHANNEL_NOTICE", "YOU_LEFT")
W.Eq(W.Keys(), "SAY YELL WHISPER EMOTE CHANNEL1 CHANNEL2", "left channel 4")

-- many events in one frame make one layout
local layouts = 0
local realLayout = Bar.Layout
Bar.Layout = function(...) layouts = layouts + 1; return realLayout(...) end
for _ = 1, 5 do W.Fire("GROUP_ROSTER_UPDATE") end
W.RunTimers()
W.Eq(layouts, 1, "refreshes are merged")
Bar.Layout = realLayout

-- hidden buttons; a zone channel stays hidden in every zone (hidden by its first word)
Bar.SetHidden("YELL", true)
Bar.SetHidden(Bar.HiddenKey("CHANNEL1", FCB.Chat.Channel(1)), true)
W.Eq(FCB.db.hidden["#General"], true, "channel hidden by its first word")
W.Eq(W.Keys(), "SAY WHISPER EMOTE CHANNEL2", "hidden buttons")
S.channels[1] = "General - Stormwind City"
W.Fire("ZONE_CHANGED_NEW_AREA")
W.Eq(W.Keys(), "SAY WHISPER EMOTE CHANNEL2", "still hidden in another zone")
Bar.SetHidden("YELL", false)
Bar.SetHidden("#General", false)
W.Eq(W.Keys(), "SAY YELL WHISPER EMOTE CHANNEL1 CHANNEL2", "shown again")

FCB.Set("reverse", true)
W.Eq(W.Keys(), "CHANNEL2 CHANNEL1 EMOTE WHISPER YELL SAY", "reverse order")
FCB.Set("reverse", false)
FCB.Set("hideAll", true)
W.Eq(W.Keys(), "", "hide all buttons")
W.Check(bar:IsShown(), "the ends stay so the options can be reached")
W.Eq(bar:GetWidth(), 2 * 7 + 2 * 3, "an empty bar is just its ends")
FCB.Set("hideAll", false)

-- size: 6 buttons of 16 with 2 between, 3 margin, 7 per end
W.Keys()
W.Eq(bar:GetWidth(), 14 + 6 + 6 * 16 + 5 * 2, "horizontal length")
W.Eq(bar:GetHeight(), 16, "horizontal thickness: the buttons (the strip is thinner)")
FCB.Set("vertical", true)
W.Keys()
W.Eq(bar:GetHeight(), 14 + 6 + 6 * 16 + 5 * 2, "vertical length")
W.Eq(bar:GetWidth(), 16, "vertical thickness")
local p = { Bar.Button("YELL"):GetPoint() }
W.Eq(p[1], "TOPLEFT")
W.Eq(p[5], -(7 + 3 + 16 + 2), "second button below the first")
FCB.Set("vertical", false)
FCB.Set("large", true)
W.Keys()
W.Eq(Bar.Button("SAY"):GetWidth(), 22, "large buttons")
W.Eq(bar:GetHeight(), 22)
FCB.Set("large", false)

-- labels: off by default; when on, on the buttons, or above them (the bar gets thicker)
local say = Bar.Button("SAY")
W.Keys()
W.Check(not say.label:IsShown(), "no labels by default")
W.Eq(bar:GetHeight(), 16, "no room taken by hidden labels")
FCB.Set("showText", true)
W.Keys()
W.Check(say.label:IsShown(), "labels on")
W.Eq(say.label:GetText(), "S")
W.Eq(say.label:GetPoint(), "CENTER")
W.Eq(bar:GetHeight(), 16, "labels on the buttons take no room")
FCB.Set("textOnButtons", false)
W.Keys()
W.Eq(say.label:GetPoint(), "BOTTOM", "label above the button")
W.Eq(bar:GetHeight(), 16 + 9 + 2, "room for the labels")
W.Eq(say.label.textColor[1], 1, "a label beside the button takes the chat colour")
FCB.Set("textOnButtons", true)
FCB.Set("showText", false)
W.Keys()
W.Check(not say.label:IsShown(), "labels off again")

-- channel buttons: number, or the name's first letter
W.Eq(Bar.Button("CHANNEL2").label:GetText(), "2")
FCB.Set("channelNumbers", false)
W.Keys()
W.Eq(Bar.Button("CHANNEL2").label:GetText(), "T")
FCB.Set("channelNumbers", true)
W.Keys()

-- the round bead by default, the square tile on request
W.Check(say.fill.texture:find("\\Round_Body$"), "round by default")
FCB.Set("style", "square")
W.Keys()
W.Check(say.fill.texture:find("\\Square_Body$"), "square tile")
W.Check(say.overlay.texture:find("\\Square_Overlay$"), "every layer follows the style")
FCB.Set("style", "nonsense")
W.Eq(FCB.Get("style"), "square", "unknown values are refused")
FCB.Set("style", "round")

-- colours follow the chat settings (body, the light inside and the flash glow)
ChatTypeInfo.SAY.r, ChatTypeInfo.SAY.g, ChatTypeInfo.SAY.b = 0.2, 0.3, 0.4
W.Fire("UPDATE_CHAT_COLOR", "SAY", 0.2, 0.3, 0.4)
W.Eq(say.fill.color[1], 0.2, "colour updated")
W.Eq(say.glow.color[3], 0.4, "glow colour updated")
W.Eq(say.flash.color[2], 0.3, "flash colour updated")

-- background off: the ends turn invisible but still work
FCB.Set("background", false)
W.Keys()
W.Check(not bar.bg:IsShown(), "no background")

-- position: above the chat tabs until moved
local point, rel, relPoint, x, y = bar:GetPoint()
W.Eq(point, "BOTTOMLEFT")
W.Eq(rel, GeneralDockManager, "anchored to the chat tabs")
W.Eq(relPoint, "TOPLEFT")
W.Eq(y, 2)

-- dragging by an end
local grip = nil
for _, f in ipairs(W.frames) do
    if f.parent == bar and f.drags then grip = f break end
end
W.Check(grip, "a grip end")
grip:RunScript("OnDragStart")
W.Check(bar.isMoving, "moving")
-- the game re-anchors a frame being dragged; a refresh meanwhile must not put it back
bar:ClearAllPoints()
bar:SetPoint("CENTER", UIParent, "CENTER", 1, 2)
W.Fire("GUILD_ROSTER_UPDATE")
W.Keys()
W.Eq(bar:GetPoint(), "CENTER", "a refresh during a drag leaves the bar under the mouse")
bar.left, bar.top = 300, 500
grip:RunScript("OnDragStop")
W.Eq(FCB.db.point.x, 300)
W.Eq(FCB.db.point.y, 500)
point, rel, relPoint, x, y = bar:GetPoint()
W.Eq(point, "TOPLEFT")
W.Eq(rel, UIParent)
W.Eq(x, 300)
W.Eq(y, 500)

-- the corner stays on screen when the scale changes
FCB.Set("scale", 2)
W.Keys()
point, rel, relPoint, x, y = bar:GetPoint()
W.Eq(x, 150, "scaled offset")
W.Eq(y, 250, "scaled offset")
W.Eq(bar:GetScale(), 2)
FCB.Set("scale", 5)
W.Eq(FCB.Get("scale"), 2, "scale out of range refused")
FCB.Set("scale", 1)

-- locked: no moving
FCB.Set("locked", true)
bar.isMoving = false
grip:RunScript("OnDragStart")
W.Check(not bar.isMoving, "locked bar does not move")
FCB.Set("locked", false)

-- reset
Bar.ResetPosition()
W.Eq(FCB.db.point, nil)
W.Eq(select(2, bar:GetPoint()), GeneralDockManager)

-- hide and show the whole bar
FCB.Set("shown", false)
W.Keys()
W.Check(not bar:IsShown(), "bar hidden")
FCB.Set("shown", true)
W.Keys()
W.Check(bar:IsShown(), "bar shown")

-- the saved table keeps only what differs from the defaults
FCB.Set("vertical", true)
W.Eq(ForeverChatBarDB.vertical, true)
FCB.Set("vertical", false)
W.Eq(ForeverChatBarDB.vertical, nil, "back to default: nothing saved")

print("test_bar: ok")
