-- ForeverChatBar: right-click menus - the bar's options (grip ends, /fcb) and each button's own.
local _, FCB = ...
local L, Chat, Bar = FCB.L, FCB.Chat, FCB.Bar

local Menu = {}
FCB.Menu = Menu

local function LockdownTooltip(tooltip)
    GameTooltip_AddErrorLine(tooltip, L["Unavailable while chat is restricted (boss fight, keystone, PvP match)."])
end

local function NormalTooltip(text)
    return function(tooltip, description)
        GameTooltip_SetTitle(tooltip, MenuUtil.GetElementText(description))
        GameTooltip_AddNormalLine(tooltip, text)
    end
end

-- A checkbox bound to a setting.
local function Check(root, text, key, tooltip)
    local box = root:CreateCheckbox(text,
        function() return FCB.Get(key) == true end,
        function() FCB.Toggle(key) end)
    if tooltip then box:SetTooltip(NormalTooltip(tooltip)) end
    return box
end

---------------------------------------------------------------------------
-- The bar's options
---------------------------------------------------------------------------
local function ButtonsSubmenu(root)
    local sub = root:CreateButton(L["Buttons"])
    for _, t in ipairs(Chat.TYPES) do
        local key = t.key
        sub:CreateCheckbox(Chat.TypeName(key),
            function() return not Bar.IsHidden(key) end,
            function() Bar.SetHidden(key, not Bar.IsHidden(key)) end)
    end
    -- channels the player is in, then hidden ones they are not in now (to bring them back)
    local listed = {}
    local channels = Chat.Channels()
    if #channels > 0 then sub:CreateDivider() end
    for _, ch in ipairs(channels) do
        local hiddenKey = Bar.HiddenKey(Chat.ChannelKey(ch.id), ch)
        if hiddenKey and not listed[hiddenKey] then
            listed[hiddenKey] = true
            sub:CreateCheckbox(ch.id .. ". " .. ch.display,
                function() return not Bar.IsHidden(hiddenKey) end,
                function() Bar.SetHidden(hiddenKey, not Bar.IsHidden(hiddenKey)) end)
        end
    end
    local others = {}
    for hiddenKey in pairs(FCB.db.hidden) do
        if hiddenKey:sub(1, 1) == "#" and not listed[hiddenKey] then others[#others + 1] = hiddenKey end
    end
    table.sort(others)
    for _, hiddenKey in ipairs(others) do
        sub:CreateCheckbox(L["%s (not joined)"]:format(hiddenKey:sub(2)),
            function() return not Bar.IsHidden(hiddenKey) end,
            function() Bar.SetHidden(hiddenKey, not Bar.IsHidden(hiddenKey)) end)
    end
end

-- A link (the project on GitHub, support the author): opens the window to copy it from (Options.lua).
local function LinkItem(root, kind)
    local Links = FCB.Links
    local url = Links.Url(kind)
    local item = root:CreateButton(Links.Label(kind), function() Links.Show(kind) end)
    item:SetTooltip(function(tooltip, description)
        GameTooltip_SetTitle(tooltip, MenuUtil.GetElementText(description))
        GameTooltip_AddHighlightLine(tooltip, url)
        GameTooltip_AddNormalLine(tooltip, L["Opens a window with the link to copy."])
    end)
    return item
end

function Menu.BuildOptions(_, root)
    root:CreateTitle("ForeverChatBar")
    Check(root, L["Vertical bar"], "vertical")
    Check(root, L["Reverse order"], "reverse")
    Check(root, L["Large buttons"], "large")
    local style = root:CreateButton(L["Button style"])
    local function IsStyle(value) return FCB.Get("style") == value end
    local function SetStyle(value) FCB.Set("style", value) end
    style:CreateRadio(L["Round"], IsStyle, SetStyle, "round")
    style:CreateRadio(L["Square"], IsStyle, SetStyle, "square")
    Check(root, L["Show button text"], "showText")
    local onButtons = Check(root, L["Text on the buttons"], "textOnButtons",
        L["Off: the text goes above the buttons (beside them on a vertical bar)."])
    onButtons:SetEnabled(function() return FCB.Get("showText") end)
    Check(root, L["Channel numbers on buttons"], "channelNumbers", L["Off: the first letter of the channel name."])
    Check(root, L["Flash on new messages"], "flashing")
    Check(root, L["Show bar background"], "background")
    root:CreateDivider()
    ButtonsSubmenu(root)
    Check(root, L["Hide all buttons"], "hideAll")
    root:CreateDivider()
    Check(root, L["Lock position"], "locked")
    root:CreateButton(L["Reset position"], function() Bar.ResetPosition() end)
    root:CreateDivider()
    for _, kind in ipairs(FCB.Links.KINDS) do LinkItem(root, kind) end
end

function Menu.OpenOptions(owner)
    MenuUtil.CreateContextMenu(owner or UIParent, Menu.BuildOptions)
end

---------------------------------------------------------------------------
-- A button's own menu
---------------------------------------------------------------------------
local function WhisperItems(root)
    local reply, retell, target = Chat.LastTell(), Chat.LastTold(), Chat.TargetName()
    local b = root:CreateButton(reply and L["Reply to %s"]:format(reply) or L["Reply"],
        function() Chat.Whisper("reply") end)
    b:SetEnabled(reply ~= nil)
    b = root:CreateButton(retell and L["Whisper %s again"]:format(retell) or L["Whisper again"],
        function() Chat.Whisper("retell") end)
    b:SetEnabled(retell ~= nil)
    b = root:CreateButton(target and L["Whisper target: %s"]:format(target) or L["Whisper target"],
        function() Chat.Whisper("target") end)
    b:SetEnabled(target ~= nil)
    root:CreateButton(L["New whisper"], function() Chat.Whisper("new") end)
end

local function ChannelItems(root, ch)
    local canManage = Chat.CanManageChannels()
    local list = root:CreateButton(L["List members"], function() Chat.ListMembers(ch.id) end)
    list:SetEnabled(canManage and ch.name ~= nil)
    local leave = root:CreateButton(L["Leave channel"], function() Chat.Leave(ch.id) end)
    leave:SetEnabled(canManage and ch.name ~= nil and not ch.community)
    if not canManage then
        list:SetTooltip(LockdownTooltip)
        leave:SetTooltip(LockdownTooltip)
    end
end

function Menu.BuildButton(button, root)
    local key = button.key
    local id = Chat.ChannelID(key)
    local ch = id and Chat.Channel(id)
    local title = Bar.Describe(key, ch)
    root:CreateTitle(title)
    if key == "WHISPER" then
        WhisperItems(root)
        root:CreateDivider()
    elseif ch then
        ChannelItems(root, ch)
        root:CreateDivider()
    end
    local sticky = root:CreateCheckbox(id and L["Sticky channels"] or L["Sticky"],
        function() return Chat.IsSticky(key) end,
        function() Chat.SetSticky(key, not Chat.IsSticky(key)) end)
    sticky:SetTooltip(NormalTooltip(id and (L["Enter reopens this chat after you send a message."] .. "\n"
        .. L["Applies to all channels at once (the game keeps one setting for them)."])
        or L["Enter reopens this chat after you send a message."]))
    local hiddenKey = Bar.HiddenKey(key, ch)
    local hide = root:CreateButton(L["Hide this button"], function() Bar.SetHidden(hiddenKey, true) end)
    hide:SetEnabled(hiddenKey ~= nil)
end

function Menu.OpenButton(button)
    MenuUtil.CreateContextMenu(button, Menu.BuildButton)
end
