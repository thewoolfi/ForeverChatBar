-- luacheck .   (~/.luarocks/bin/luacheck)
std = "lua51"
max_line_length = 130
exclude_files = { "tests/", "tools/", ".release/" }

globals = {
    "ForeverChatBar", "ForeverChatBarDB", "SlashCmdList",
    "SLASH_FOREVERCHATBAR1", "SLASH_FOREVERCHATBAR2", "BINDING_HEADER_FOREVERCHATBAR",
}

read_globals = {
    -- Lua extensions of the game
    "wipe", "strtrim", "strlenutf8", "issecretvalue", "geterrorhandler",
    -- frames and UI
    "CreateFrame", "UIParent", "GameTooltip", "DEFAULT_CHAT_FRAME", "STANDARD_TEXT_FONT",
    "GameTooltip_SetTitle", "GameTooltip_AddNormalLine", "PlaySound", "SOUNDKIT", "EventRegistry",
    "DISABLED_FONT_COLOR", "NORMAL_FONT_COLOR", "HIGHLIGHT_FONT_COLOR",
    "Settings", "SettingsPanel", "CreateSettingsButtonInitializer", "MinimalSliderWithSteppersMixin",
    "CreateSettingsListSectionHeaderInitializer", "BACKDROP_DIALOG_32_32",
    -- mouse and keyboard
    "GetCurrentKeyBoardFocus", "IsControlKeyDown", "IsMetaKeyDown", "IsAltKeyDown", "IsKeyDown", "IsMouseButtonDown",
    "GetMouseFoci", "DoesAncestryIncludeAny", "GetCursorPosition",
    "GetBindingKey", "SetOverrideBinding", "ClearOverrideBindings",
    -- chat
    "ChatFrameUtil", "ChatTypeInfo", "C_ChatInfo", "GetChannelName", "ListChannelByName", "LeaveChannelByName",
    "BNet_GetBNetIDAccount",
    -- game state
    "InCombatLockdown", "C_AddOns", "GetAddOnMetadata", "C_Timer", "GetTime", "GetLocale", "Constants",
    "LE_PARTY_CATEGORY_HOME", "LE_PARTY_CATEGORY_INSTANCE", "IsInGroup", "IsInRaid", "IsInGuild",
    "UnitIsGroupLeader", "UnitIsGroupAssistant", "IsEveryoneAssistant", "C_GuildInfo",
    "UnitExists", "UnitIsPlayer", "UnitIsUnit", "UnitIsFriend", "GetUnitName", "UnitGUID",
}
