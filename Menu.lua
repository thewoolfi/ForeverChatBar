-- ForeverChatBar: right-click menus - the bar's options (grip ends, /fcb) and each button's own.
--
-- The menu is the addon's own frames with the look of the game's menus, not one of the game's
-- (MenuUtil): with the gamepad interface on, a game menu opened by an addon taints the handling of
-- the gamepad's buttons, and closing a window with B is refused from then on (WoWUIBugs #896). And
-- a row of a game menu runs addon code, which may not open the chat input: here the rows that start
-- a whisper are link buttons, like the buttons on the bar (see Chat.lua).
local _, FCB = ...
local L, Chat, Bar = FCB.L, FCB.Chat, FCB.Bar

local Menu = {}
FCB.Menu = Menu

---------------------------------------------------------------------------
-- What the menus say. An item: { text =, kind = "title" | "check" | "radio" | "divider" (none: a
-- plain row), click =, checked =, enabled = (a function, or false), items = (its submenu), tip =,
-- link = (the row is this chat link; false: there is none now, the row is grey) }
---------------------------------------------------------------------------
local DIVIDER = { kind = "divider" }

-- A checkbox bound to a setting.
local function Check(text, key, tip)
    return { kind = "check", text = text, tip = tip,
        checked = function() return FCB.Get(key) == true end,
        click = function() FCB.Toggle(key) end }
end

-- A checkbox for a button being on the bar.
local function ShownCheck(text, hiddenKey)
    return { kind = "check", text = text,
        checked = function() return not Bar.IsHidden(hiddenKey) end,
        click = function() Bar.SetHidden(hiddenKey, not Bar.IsHidden(hiddenKey)) end }
end

local function StyleItems()
    local items = {}
    for i, style in ipairs({ "round", "square" }) do
        items[i] = { kind = "radio", text = i == 1 and L["Round"] or L["Square"],
            checked = function() return FCB.Get("style") == style end,
            click = function() FCB.Set("style", style) end }
    end
    return items
end

local function ButtonItems()
    local items = {}
    for i, t in ipairs(Chat.TYPES) do items[i] = ShownCheck(Chat.TypeName(t.key), t.key) end
    -- channels the player is in, then hidden ones they are not in now (to bring them back)
    local listed = {}
    local channels = Chat.Channels()
    if #channels > 0 then items[#items + 1] = DIVIDER end
    for _, ch in ipairs(channels) do
        local hiddenKey = Bar.HiddenKey(Chat.ChannelKey(ch.id), ch)
        if hiddenKey and not listed[hiddenKey] then
            listed[hiddenKey] = true
            items[#items + 1] = ShownCheck(ch.id .. ". " .. ch.display, hiddenKey)
        end
    end
    local others = {}
    for hiddenKey in pairs(FCB.db.hidden) do
        if hiddenKey:sub(1, 1) == "#" and not listed[hiddenKey] then others[#others + 1] = hiddenKey end
    end
    table.sort(others)
    for _, hiddenKey in ipairs(others) do
        items[#items + 1] = ShownCheck(L["%s (not joined)"]:format(hiddenKey:sub(2)), hiddenKey)
    end
    return items
end

-- The bar's options.
function Menu.Options()
    local onButtons = Check(L["Text on the buttons"], "textOnButtons",
        L["Off: the text goes above the buttons (beside them on a vertical bar)."])
    onButtons.enabled = function() return FCB.Get("showText") end
    local items = {
        { kind = "title", text = "ForeverChatBar" },
        Check(L["Vertical bar"], "vertical"),
        Check(L["Reverse order"], "reverse"),
        Check(L["Large buttons"], "large"),
        { text = L["Button style"], items = StyleItems() },
        Check(L["Show button text"], "showText"),
        onButtons,
        Check(L["Channel numbers on buttons"], "channelNumbers", L["Off: the first letter of the channel name."]),
        Check(L["Flash on new messages"], "flashing"),
        Check(L["Show bar background"], "background"),
        DIVIDER,
        { text = L["Buttons"], items = ButtonItems() },
        Check(L["Hide all buttons"], "hideAll"),
        DIVIDER,
        Check(L["Lock position"], "locked"),
        { text = L["Reset position"], click = function() Bar.ResetPosition() end },
        DIVIDER,
    }
    -- links (the project on GitHub, support the author) open the window to copy them from (Options.lua)
    for _, kind in ipairs(FCB.Links.KINDS) do
        items[#items + 1] = { text = FCB.Links.Label(kind), click = function() FCB.Links.Show(kind) end,
            tip = FCB.Links.Url(kind) .. "\n" .. L["Opens a window with the link to copy."] }
    end
    return items
end

local function WhisperItems(items)
    local reply, retell, target = Chat.LastTell(), Chat.LastTold(), Chat.TargetName()
    local function Row(mode, text)
        items[#items + 1] = { text = text, link = Chat.WhisperLink(mode) or false }
    end
    Row("reply", reply and L["Reply to %s"]:format(reply) or L["Reply"])
    Row("retell", retell and L["Whisper %s again"]:format(retell) or L["Whisper again"])
    Row("target", target and L["Whisper target: %s"]:format(target) or L["Whisper target"])
    Row("new", L["New whisper"])
end

local function ChannelItems(items, ch)
    local canManage = Chat.CanManageChannels()
    local tip = not canManage and L["Unavailable while chat is restricted (boss fight, keystone, PvP match)."] or nil
    items[#items + 1] = { text = L["List members"], tip = tip, enabled = canManage and ch.name ~= nil,
        click = function() Chat.ListMembers(ch.id) end }
    items[#items + 1] = { text = L["Leave channel"], tip = tip,
        enabled = canManage and ch.name ~= nil and not ch.community, click = function() Chat.Leave(ch.id) end }
end

-- The menu of a button of the bar.
function Menu.Button(key)
    local id = Chat.ChannelID(key)
    local ch = id and Chat.Channel(id)
    local items = { { kind = "title", text = (Bar.Describe(key, ch)) } }
    if key == "WHISPER" then
        WhisperItems(items)
        items[#items + 1] = DIVIDER
    elseif ch then
        ChannelItems(items, ch)
        items[#items + 1] = DIVIDER
    end
    local tip = L["Enter reopens this chat after you send a message."]
    if id then
        tip = tip .. "\n" .. L["Applies to all channels at once (the game keeps one setting for them)."]
    end
    items[#items + 1] = { kind = "check", text = id and L["Sticky channels"] or L["Sticky"], tip = tip,
        checked = function() return Chat.IsSticky(key) end,
        click = function() Chat.SetSticky(key, not Chat.IsSticky(key)) end }
    local hiddenKey = Bar.HiddenKey(key, ch)
    items[#items + 1] = { text = L["Hide this button"], enabled = hiddenKey ~= nil,
        click = function() Bar.SetHidden(hiddenKey, true) end }
    return items
end

---------------------------------------------------------------------------
-- The menu's frames: textures, sizes and distances of the game's own (Blizzard_Menu/Mainline)
---------------------------------------------------------------------------
local ROW, LINE = 20, 13                       -- height of a row and of a divider
local LEFT, TOP, RIGHT, BOTTOM = 8, 8, 8, 15   -- from the panel's edge to its rows
local EXTRA = 20                               -- a row's width beyond its content
local MARKS = {
    check = { box = "common-dropdown-ticksquare", tick = "common-dropdown-icon-checkmark-yellow", x = 0, tickX = 2,
        tickY = 1, gap = 7, textY = 1 },
    radio = { box = "common-dropdown-tickradial", tick = "common-dropdown-icon-radialtick-yellow", x = -3, tickX = 0,
        tickY = 0, gap = 1, textY = 0 },
}
local panels = {} -- the menu and its submenu, made on first use

local function IsEnabled(item)
    if type(item.enabled) == "function" then return item.enabled() == true end
    return item.enabled ~= false and item.link ~= false
end

local function CloseFrom(level)
    for i = level, #panels do panels[i]:Hide() end
end

function Menu.Close() CloseFrom(1) end

-- The look of a row that can change while the menu is open.
local function UpdateRow(row)
    local item, enabled = row.item, IsEnabled(row.item)
    local color = not enabled and DISABLED_FONT_COLOR or item.kind == "title" and NORMAL_FONT_COLOR
        or HIGHLIGHT_FONT_COLOR
    row.text:SetTextColor(color:GetRGB())
    row.tick:SetShown(item.checked ~= nil and item.checked())
    row.box:SetDesaturated(not enabled)
    row.tick:SetDesaturated(not enabled)
end

local function UpdateRows()
    for _, panel in ipairs(panels) do
        if panel:IsShown() then
            for _, row in ipairs(panel.current) do UpdateRow(row) end
        end
    end
end

local OpenPanel

local function RowOver(row, isOver)
    local item, panel = row.item, row.panel
    if not item or item.kind == "title" or item.kind == "divider" then return end
    row.glow:SetShown(isOver)
    row.glow:SetAlpha(IsEnabled(item) and 1 or 0.4)
    if GameTooltip:GetOwner() == row then GameTooltip:Hide() end
    if not isOver then return end
    if item.items then
        OpenPanel(panel.depth + 1, item.items, row)
    else
        CloseFrom(panel.depth + 1)
    end
    if item.tip then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip_SetTitle(GameTooltip, item.text)
        GameTooltip_AddNormalLine(GameTooltip, item.tip)
        GameTooltip:Show()
    end
end

local function RowClick(row)
    local item = row.item
    if not item.click or not IsEnabled(item) then return end
    item.click()
    if item.checked then
        PlaySound(item.checked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        UpdateRows() -- a box stays open for the next one
    else
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Menu.Close()
    end
end

local function CreateRow(panel, isLink)
    local row = isLink and Chat.CreateLinkButton(panel) or CreateFrame("Button", nil, panel)
    row.panel = panel
    row.glow = row:CreateTexture(nil, "BACKGROUND")
    row.glow:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.glow:SetBlendMode("ADD")
    row.glow:SetAllPoints(row)
    row.box = row:CreateTexture(nil, "ARTWORK")
    row.tick = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.arrow = row:CreateTexture(nil, "ARTWORK")
    row.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    row.arrow:SetSize(16, 16)
    row.arrow:SetPoint("RIGHT")
    row.line = row:CreateTexture(nil, "ARTWORK")
    row.line:SetTexture("Interface\\Common\\UI-TooltipDivider-Transparent")
    row.line:SetHeight(LINE)
    row.line:SetPoint("LEFT")
    row.line:SetPoint("RIGHT")
    row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.text:SetHeight(ROW)
    if isLink then
        row.OnOver = RowOver
        -- the game opens the whisper on this very click: the menu goes away a frame later
        row.OnPressed = function(_, which) if which == "LeftButton" then C_Timer.After(0, Menu.Close) end end
    else
        row:SetScript("OnEnter", function(self) RowOver(self, true) end)
        row:SetScript("OnLeave", function(self) RowOver(self, false) end)
        row:SetScript("OnClick", RowClick)
    end
    return row
end

-- Puts an item into a row; returns the width it needs.
local function FillRow(row, item)
    row.item = item
    row.glow:Hide()
    row.arrow:SetShown(item.items ~= nil)
    row.line:SetShown(item.kind == "divider")
    row.text:SetText(item.text or "")
    row.text:ClearAllPoints()
    local mark, width = MARKS[item.kind], 0
    row.box:SetShown(mark ~= nil)
    if mark then
        row.box:SetAtlas(mark.box, true)
        row.box:ClearAllPoints()
        row.box:SetPoint("LEFT", row, "LEFT", mark.x, 0)
        row.tick:SetAtlas(mark.tick, true)
        row.tick:ClearAllPoints()
        row.tick:SetPoint("CENTER", row.box, "CENTER", mark.tickX, mark.tickY)
        row.text:SetPoint("LEFT", row.box, "RIGHT", mark.gap, mark.textY)
        width = mark.x + row.box:GetWidth() + mark.gap
    else
        row.text:SetPoint("LEFT")
    end
    UpdateRow(row)
    return width + row.text:GetStringWidth() + (item.items and 16 or 0)
end

local function CreatePanel(level)
    local panel = CreateFrame("Frame", nil, panels[level - 1] or UIParent)
    panel:Hide()
    panel.depth, panel.current, panel.rows, panel.links = level, {}, {}, {}
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true) -- (a click between the rows stays in the menu)
    panel.bg = panel:CreateTexture(nil, "BACKGROUND")
    panel.bg:SetAtlas("common-dropdown-bg")
    panel.bg:SetPoint("TOPLEFT", panel, "TOPLEFT", -10, 3)
    panel.bg:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 10, -3)
    panel.bg:SetAlpha(0.925)
    if level == 1 then
        panel:RegisterEvent("GLOBAL_MOUSE_DOWN")
        panel:SetScript("OnEvent", function(self) -- a click anywhere else closes the menu
            if not self:IsShown() then return end
            for _, p in ipairs(panels) do
                if p:IsShown() and p:IsMouseOver() then return end
            end
            Menu.Close()
        end)
        panel:SetScript("OnKeyDown", function(self, key)
            if key ~= "ESCAPE" then return end
            if not InCombatLockdown() then self:SetPropagateKeyboardInput(false) end -- (this Esc is ours)
            Menu.Close()
        end)
    end
    panel:SetScript("OnHide", function(self)
        self:Hide() -- (hidden with its parent: it doesn't come back with it)
        if GameTooltip:GetOwner() and GameTooltip:GetOwner().panel == self then GameTooltip:Hide() end
    end)
    panels[level] = panel
    return panel
end

-- The first panel opens at the mouse, a submenu beside its row; both turn towards the screen's middle
-- where there is no room.
local function PlacePanel(panel, row)
    panel:ClearAllPoints()
    if not row then
        local x, y = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        x, y = x / scale, y / scale
        panel:SetPoint(y < panel:GetHeight() and "BOTTOMLEFT" or "TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        return
    end
    local up = (row:GetTop() or 0) + TOP < panel:GetHeight()
    local left = (row:GetRight() or 0) + LEFT + panel:GetWidth() > UIParent:GetWidth()
    local side = up and "BOTTOM" or "TOP"
    panel:SetPoint(side .. (left and "RIGHT" or "LEFT"), row, side .. (left and "LEFT" or "RIGHT"),
        left and -RIGHT or LEFT, up and -BOTTOM or TOP)
end

function OpenPanel(level, items, parentRow)
    local panel = panels[level] or CreatePanel(level)
    if panel:IsShown() and panel.items == items then return end
    CloseFrom(level)
    panel.items = items
    for _, row in ipairs(panel.current) do row:Hide() end
    wipe(panel.current)
    local used, width, height = { rows = 0, links = 0 }, 50, 0
    for i, item in ipairs(items) do
        local pool = item.link and "links" or "rows"
        used[pool] = used[pool] + 1
        local row = panel[pool][used[pool]] or CreateRow(panel, item.link)
        panel[pool][used[pool]] = row
        panel.current[i] = row
        width = math.max(width, math.ceil(FillRow(row, item)))
        row:SetHeight(item.kind == "divider" and LINE or ROW)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", LEFT, -TOP - height)
        height = height + row:GetHeight()
        if item.link then Chat.SetLink(row, item.link) end
    end
    width = width + EXTRA
    for i, row in ipairs(panel.current) do
        row:SetWidth(width)
        if items[i].link then Chat.FitLink(row, width, ROW) end
        row:Show()
    end
    panel:SetSize(LEFT + width + RIGHT, TOP + height + BOTTOM)
    PlacePanel(panel, parentRow)
    panel:Show()
end

local function Open(items)
    OpenPanel(1, items)
    local panel = panels[1]
    -- Esc closes it, the other keys pass through (the game lets addons say so only outside a fight)
    local canListen = not InCombatLockdown()
    if canListen then panel:SetPropagateKeyboardInput(true) end
    panel:EnableKeyboard(canListen)
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
end

function Menu.OpenOptions() Open(Menu.Options()) end
function Menu.OpenButton(button) Open(Menu.Button(button.key)) end

-- The rows of the open menu (2: of its submenu), for the tests.
function Menu.Rows(level)
    local panel = panels[level or 1]
    return panel and panel:IsShown() and panel.current or {}
end
