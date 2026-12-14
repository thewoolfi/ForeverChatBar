-- ForeverChatBar: the page in Esc > Options > AddOns, and the links to the project on GitHub and to
-- support the author (on that page and at the bottom of the bar's right-click menu).
-- The page has the same settings as the bar's menu; both read and write FCB.Get/FCB.Set, so they
-- always agree. The page is only registered, never opened from code (opening the options panel from
-- addon code taints it).
local _, FCB = ...
local L = FCB.L

local Options = {}
FCB.Options = Options

---------------------------------------------------------------------------
-- Links. The game can't open a browser: a small window shows the link, selected for Ctrl+C.
-- It is the addon's own frame (no Blizzard popup, nothing added to UISpecialFrames), and it takes the
-- keyboard focus only when nothing else has it: moving the focus away from another input runs that
-- input's own handlers inside this addon's code - for the chat input that would carry the addon's
-- taint into chat. Then the player clicks the link instead.
---------------------------------------------------------------------------
local Links = {}
FCB.Links = Links
Links.KINDS = { "github", "support" }

local COPIED_CLOSE = 1 -- seconds the window stays open after Ctrl+C
local HINT_COLOR = { 0.62, 0.62, 0.62 }
local COPIED_COLOR = { 0.3, 1, 0.3 }

function Links.Url(kind)
    if kind == "github" then return FCB.URL_GITHUB end
    return FCB.URL_SUPPORT
end

-- The name in the bar's menu and on the options page.
function Links.Label(kind)
    if kind == "github" then return L["The project on GitHub"] end
    return L["Support the author"]
end

-- The window's title and text.
local function Texts(kind)
    if kind == "github" then
        return L["ForeverChatBar on GitHub"],
            L["Source code, releases and bug reports. Copy the link and open it in your browser:"]
    end
    return L["Support ForeverChatBar"],
        L["If the addon is useful to you - thank you for your support! Copy the link and open it in your browser:"]
end

local window -- made on first use

local function SetHint(text, color)
    window.hint:SetText(text)
    window.hint:SetTextColor(color[1], color[2], color[3])
end

-- Height from the texts (a long text wraps to more lines).
local function Fit()
    local d = window
    local height = 22 + d.title:GetStringHeight() + 8 + d.body:GetStringHeight() + 12 + d.edit:GetHeight()
        + 8 + d.hint:GetStringHeight() + 12 + d.close:GetHeight() + 16
    d:SetHeight(math.ceil(height))
end

local function CreateWindow()
    local d = CreateFrame("Frame", "ForeverChatBarLinkFrame", UIParent)
    d:Hide() -- before the input exists: an input that appears takes the keyboard focus unless told not to
    window = d
    d:SetSize(440, 160)
    d:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    d:SetFrameStrata("FULLSCREEN_DIALOG") -- above the options panel
    d:SetToplevel(true)
    d:SetClampedToScreen(true)
    d:EnableMouse(true)
    d:SetMovable(true)
    if d.SetDontSavePosition then d:SetDontSavePosition(true) end
    d:RegisterForDrag("LeftButton")
    d:SetScript("OnDragStart", d.StartMoving)
    d:SetScript("OnDragStop", d.StopMovingOrSizing)

    -- the game's dialog border; the older backdrop if that template is gone
    local ok, border = pcall(CreateFrame, "Frame", nil, d, "DialogBorderTemplate")
    if ok and border then
        border:SetAllPoints()
    else
        border = CreateFrame("Frame", nil, d, "BackdropTemplate")
        border:SetAllPoints()
        border:SetBackdrop(BACKDROP_DIALOG_32_32)
    end

    d.title = d:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    d.title:SetPoint("TOP", d, "TOP", 0, -22)
    d.body = d:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    d.body:SetWidth(392)
    d.body:SetSpacing(2)
    d.body:SetPoint("TOP", d.title, "BOTTOM", 0, -8)

    local edit = CreateFrame("EditBox", nil, d, "InputBoxTemplate")
    edit:SetAutoFocus(false)
    edit:SetSize(380, 22)
    edit:SetPoint("TOP", d.body, "BOTTOM", 3, -12) -- the template's border sticks out 5 px on the left
    -- read only: whatever is typed or cut, the link comes back, selected
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput and self:GetText() ~= d.url then
            self:SetText(d.url)
            self:HighlightText()
        end
    end)
    edit:SetScript("OnEditFocusGained", function(self)
        self:HighlightText()
        if not d.copied then SetHint(L["Ctrl+C to copy"], HINT_COLOR) end
    end)
    edit:SetScript("OnEditFocusLost", function(self)
        self:HighlightText(0, 0)
        if not d.copied then SetHint(L["Click the link, then Ctrl+C to copy"], HINT_COLOR) end
    end)
    edit:SetScript("OnMouseUp", function(self) -- a click inside selects the whole link again
        if self:HasFocus() then self:HighlightText() end
    end)
    edit:SetScript("OnEscapePressed", function() d:Hide() end)
    edit:SetScript("OnEnterPressed", function() d:Hide() end)
    edit:SetScript("OnKeyDown", function(_, key)
        if key ~= "C" or not (IsControlKeyDown() or (IsMetaKeyDown ~= nil and IsMetaKeyDown())) then return end
        d.copied = true
        SetHint(L["Copied"], COPIED_COLOR)
        local token = d.token
        C_Timer.After(COPIED_CLOSE, function()
            if d.token == token and d:IsShown() then d:Hide() end -- not if it was opened again since
        end)
    end)
    d.edit = edit

    d.hint = d:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    d.hint:SetPoint("TOP", edit, "BOTTOM", -3, -8)

    d.close = CreateFrame("Button", nil, d, "UIPanelButtonTemplate")
    d.close:SetSize(120, 22)
    d.close:SetPoint("BOTTOM", d, "BOTTOM", 0, 16)
    d.close:SetText(L["Close"])
    d.close:SetScript("OnClick", function() d:Hide() end)
    return d
end

-- Show a link ("github" or "support") in the window.
function Links.Show(kind)
    local d = window or CreateWindow()
    d.token = (d.token or 0) + 1
    d.kind, d.url, d.copied = kind, Links.Url(kind), nil
    local title, body = Texts(kind)
    d.title:SetText(title)
    d.body:SetText(body)
    d.edit:SetText(d.url)
    Fit()
    d:Show()
    d:Raise()
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if GetCurrentKeyBoardFocus and (focus == nil or focus == d.edit) then
        d.edit:SetFocus()
        d.edit:HighlightText()
        SetHint(L["Ctrl+C to copy"], HINT_COLOR)
    else
        d.edit:HighlightText()
        SetHint(L["Click the link, then Ctrl+C to copy"], HINT_COLOR)
    end
    return d
end

function Links.Window() return window end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
local settings = {} -- setting key -> Blizzard setting object
local fromPanel = false -- a change made on the page itself (it updates its own control)

local function Register()
    local category = Settings.RegisterVerticalLayoutCategory("ForeverChatBar")
    Options.category = category

    local function Proxy(key, varType, name)
        local setting = Settings.RegisterProxySetting(category, "FOREVERCHATBAR_" .. key:upper(), varType, name,
            FCB.DEFAULTS[key], function() return FCB.Get(key) end,
            function(value)
                fromPanel = true
                FCB.Set(key, value)
                fromPanel = false
            end)
        settings[key] = setting
        return setting
    end

    local function Checkbox(key, name, tooltip)
        Settings.CreateCheckbox(category, Proxy(key, Settings.VarType.Boolean, name), tooltip)
    end

    Checkbox("shown", L["Show the bar"], L["Right-click the ends of the bar for these options in game."])
    Checkbox("vertical", L["Vertical bar"])
    Checkbox("reverse", L["Reverse order"])
    Checkbox("large", L["Large buttons"])

    local function StyleOptions()
        local container = Settings.CreateControlTextContainer()
        container:Add("round", L["Round"])
        container:Add("square", L["Square"])
        return container:GetData()
    end
    Settings.CreateDropdown(category, Proxy("style", Settings.VarType.String, L["Button style"]), StyleOptions)

    local scaleOptions = Settings.CreateSliderOptions(0.5, 2, 0.05)
    if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
        scaleOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            return ("%d%%"):format(math.floor(value * 100 + 0.5))
        end)
    end
    Settings.CreateSlider(category, Proxy("scale", Settings.VarType.Number, L["Scale"]), scaleOptions)

    Checkbox("showText", L["Show button text"])
    Checkbox("textOnButtons", L["Text on the buttons"],
        L["Off: the text goes above the buttons (beside them on a vertical bar)."])
    Checkbox("channelNumbers", L["Channel numbers on buttons"], L["Off: the first letter of the channel name."])
    Checkbox("flashing", L["Flash on new messages"])
    Checkbox("background", L["Show bar background"])
    Checkbox("hideAll", L["Hide all buttons"])
    Checkbox("locked", L["Lock position"])

    if CreateSettingsButtonInitializer and SettingsPanel and SettingsPanel.GetLayout then
        local layout = SettingsPanel:GetLayout(category)
        layout:AddInitializer(CreateSettingsButtonInitializer(L["Position"], L["Reset position"],
            function() FCB.Bar.ResetPosition() end, L["Puts the bar back above the chat window."], true))
        if CreateSettingsListSectionHeaderInitializer then
            layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(L["Links"]))
        end
        for _, kind in ipairs(Links.KINDS) do
            layout:AddInitializer(CreateSettingsButtonInitializer(Links.Label(kind), L["Show link"],
                function() Links.Show(kind) end, Links.Url(kind) .. "\n" .. L["Opens a window with the link to copy."],
                true))
        end
    end

    Settings.RegisterAddOnCategory(category)
end

-- A change from the bar's menu or /fcb: refresh the control if the page is open.
FCB.On("FCB_SETTING", function(key)
    if fromPanel then return end
    local setting = settings[key]
    if setting and setting.NotifyUpdate then setting:NotifyUpdate() end
end)

FCB.On("FCB_LOADED", function()
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting) then return end
    -- the bar works without this page: an options-API change must not take it down
    local ok, err = pcall(Register)
    if not ok then geterrorhandler()(err) end
end)
