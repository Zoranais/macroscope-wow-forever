std = "lua51"
max_line_length = 120
globals = { "MacroScopeDB", "MacroScopeNames", "SLASH_MACROSCOPE1", "SLASH_MACROSCOPE2", "SlashCmdList" }
read_globals = {
    "C_Spell", "C_Item", "CreateFrame", "CreateFont", "UIParent", "UISpecialFrames", "GameTooltip",
    "GameTooltip_Hide", "GetCursorInfo", "ClearCursor", "GetMacroIndexByName", "GetMacroBody", "CreateMacro",
    "EditMacro", "InCombatLockdown", "GetLocale", "ChatFontNormal", "UIErrorsFrame",
    "ButtonFrameTemplate_HidePortrait", "GetNumMacros", "GetMacroInfo", "C_AddOns", "LoadAddOn",
    "C_SpellBook", "IsPlayerSpell", "IsAltKeyDown", "GetTime", "GetCursorPosition", "C_Timer", "PickupMacro",
    "ShowMacroFrame", "MacroFrame", "ShowUIPanel", "HideUIPanel", "MacroNewButton", "Minimap",
    "MacroScopeFrame", "tinsert", "strtrim",
}
files["tests"] = { std = "+busted" }
exclude_files = { "tools", "locales" }
