std = "lua51"
max_line_length = 120
codes = true
exclude_files = { "tests/fixtures/**" }
ignore = {
	"212/self", -- unused self in methods
}

files["LootRoute/**"] = {
	globals = {
		"LootRouteDB",
		"LootRouteCharDB",
		"SLASH_LOOTROUTE1",
		"SLASH_LOOTROUTE2",
		"SlashCmdList",
		"LootRoute_OnAddonCompartmentClick",
		"UISpecialFrames",
	},
	read_globals = {
		-- WoW API and FrameXML used by the addon
		"C_AddOns", "C_Item", "Minimap", "GetCursorPosition", "CombatLogGetCurrentEventInfo", "strsplit", "C_TooltipInfo", "WorldFrame", "GetBuildInfo", "GetTime", "UIErrorsFrame", "GetNumLootItems", "GetLootSlotLink", "GetLootRollItemLink", "GetItemStats", "C_Reputation", "C_Timer", "CreateFrame", "Enum", "FauxScrollFrame_GetOffset",
		"FauxScrollFrame_OnVerticalScroll", "FauxScrollFrame_SetOffset", "FauxScrollFrame_Update", "GameTooltip",
		"GameTooltip_Hide", "GetFactionInfoByID", "GetInstanceInfo", "GetItemCount", "GetItemInfo",
		"GetNumSavedInstances", "GetRealZoneText", "GetSavedInstanceInfo", "ChatEdit_InsertLink",
		"InCombatLockdown", "IsEquippedItem", "IsModifiedClick", "ITEM_QUALITY_COLORS", "ItemRefTooltip",
		"LootRouteFrame", "PanelTemplates_DeselectTab", "PanelTemplates_SelectTab", "PanelTemplates_TabResize",
		"PlaySound", "RequestRaidInfo", "SEARCH", "SetPortraitToTexture", "SOUNDKIT", "TooltipDataProcessor",
		"UIParent", "UnitClass", "UnitFactionGroup", "UnitLevel", "geterrorhandler", "hooksecurefunc", "time",
		"unpack",
	},
}

files["tests/**"] = {
	allow_defined_top = true,
	ignore = { "631", "142", "143", "122" }, -- long lines; stubbing string.split and other WoW globals
	globals = { "_G", "AtlasLoot", "C_Item", "C_Map", "C_Timer", "CreateFrame", "FACTION_ALLIANCE", "FACTION_HORDE",
		"GetFactionInfoByID", "GetItemIcon", "GetItemInfo", "GetItemSetInfo", "GetSpellTexture", "InCombatLockdown",
		"SlashCmdList", "UISpecialFrames", "UNKNOWN", "UnitClass", "UnitFactionGroup", "UnitLevel", "geterrorhandler",
		"hooksecurefunc", "strsplit", "time", "unpack", "getfenv" },
}
