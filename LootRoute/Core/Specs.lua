local _, ns = ...

-- Specs: which items suit which spec, judged from the item's stats.
-- Each spec has a role; each role has the stats it wants. An item suits a role if it has one of those stats.
-- Items with no role stats at all (only stamina, armour, resistances...) suit everyone.
local Specs = {}
ns.Specs = Specs

Specs.ROLE_STATS = {
	strMelee = { str = true, agi = true, ap = true, hit = true, crit = true },
	agiMelee = { agi = true, str = true, ap = true, hit = true, crit = true },
	hunter = { agi = true, ap = true, rap = true, hit = true, crit = true },
	tank = { defense = true, dodge = true, parry = true, block = true, blockValue = true, str = true, agi = true },
	caster = { int = true, spellPower = true, spellDamage = true, spellHit = true, spellCrit = true },
	healer = { int = true, spellPower = true, healing = true, mp5 = true, spirit = true, spellCrit = true },
}

-- Stats that only make sense for some roles. A plain-Strength item doesn't suit a mage just because
-- the "everyone" rule would otherwise apply.
Specs.ALL_ROLE_STATS = {}
for _, stats in pairs(Specs.ROLE_STATS) do
	for stat in pairs(stats) do
		Specs.ALL_ROLE_STATS[stat] = true
	end
end

-- Classic talent trees. short is used for the small badges on item rows.
Specs.BY_CLASS = {
	WARRIOR = {
		{ key = "arms", name = "Arms", short = "Arms", role = "strMelee" },
		{ key = "fury", name = "Fury", short = "Fury", role = "strMelee" },
		{ key = "prot", name = "Protection", short = "Prot", role = "tank" },
	},
	PALADIN = {
		{ key = "holy", name = "Holy", short = "Holy", role = "healer" },
		{ key = "prot", name = "Protection", short = "Prot", role = "tank" },
		{ key = "ret", name = "Retribution", short = "Ret", role = "strMelee" },
	},
	HUNTER = {
		{ key = "bm", name = "Beast Mastery", short = "BM", role = "hunter" },
		{ key = "mm", name = "Marksmanship", short = "MM", role = "hunter" },
		{ key = "surv", name = "Survival", short = "Surv", role = "hunter" },
	},
	ROGUE = {
		{ key = "assa", name = "Assassination", short = "Assa", role = "agiMelee" },
		{ key = "combat", name = "Combat", short = "Combat", role = "agiMelee" },
		{ key = "sub", name = "Subtlety", short = "Sub", role = "agiMelee" },
	},
	PRIEST = {
		{ key = "disc", name = "Discipline", short = "Disc", role = "healer" },
		{ key = "holy", name = "Holy", short = "Holy", role = "healer" },
		{ key = "shadow", name = "Shadow", short = "Shadow", role = "caster" },
	},
	SHAMAN = {
		{ key = "ele", name = "Elemental", short = "Ele", role = "caster" },
		{ key = "enh", name = "Enhancement", short = "Enh", role = "strMelee" },
		{ key = "resto", name = "Restoration", short = "Resto", role = "healer" },
	},
	MAGE = {
		{ key = "arcane", name = "Arcane", short = "Arcane", role = "caster" },
		{ key = "fire", name = "Fire", short = "Fire", role = "caster" },
		{ key = "frost", name = "Frost", short = "Frost", role = "caster" },
	},
	WARLOCK = {
		{ key = "affli", name = "Affliction", short = "Affli", role = "caster" },
		{ key = "demo", name = "Demonology", short = "Demo", role = "caster" },
		{ key = "destro", name = "Destruction", short = "Destro", role = "caster" },
	},
	DRUID = {
		{ key = "balance", name = "Balance", short = "Balance", role = "caster" },
		{ key = "bear", name = "Feral (Bear)", short = "Bear", role = "tank" },
		{ key = "cat", name = "Feral (Cat)", short = "Cat", role = "agiMelee" },
		{ key = "resto", name = "Restoration", short = "Resto", role = "healer" },
	},
}

function Specs.ForClass(classFile)
	return Specs.BY_CLASS[classFile] or {}
end

--- Does an item with these stats suit a role?
function Specs.Suits(stats, role)
	local wanted = Specs.ROLE_STATS[role]
	if not wanted then
		return true
	end
	local anyRoleStat = false
	for stat in pairs(stats) do
		if wanted[stat] then
			return true
		end
		anyRoleStat = anyRoleStat or Specs.ALL_ROLE_STATS[stat] == true
	end
	return not anyRoleStat
end

---------------------------------------------------------------------------
-- Reading stats
---------------------------------------------------------------------------
-- GetItemStats keys (the same in every language) -> our stat names.
Specs.STAT_KEYS = {
	ITEM_MOD_STRENGTH_SHORT = "str",
	ITEM_MOD_AGILITY_SHORT = "agi",
	ITEM_MOD_INTELLECT_SHORT = "int",
	ITEM_MOD_SPIRIT_SHORT = "spirit",
	ITEM_MOD_ATTACK_POWER_SHORT = "ap",
	ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "rap",
	ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "defense",
	ITEM_MOD_DODGE_RATING_SHORT = "dodge",
	ITEM_MOD_PARRY_RATING_SHORT = "parry",
	ITEM_MOD_BLOCK_RATING_SHORT = "block",
	ITEM_MOD_BLOCK_VALUE_SHORT = "blockValue",
	ITEM_MOD_HIT_RATING_SHORT = "hit",
	ITEM_MOD_HIT_MELEE_RATING_SHORT = "hit",
	ITEM_MOD_HIT_RANGED_RATING_SHORT = "hit",
	ITEM_MOD_CRIT_RATING_SHORT = "crit",
	ITEM_MOD_CRIT_MELEE_RATING_SHORT = "crit",
	ITEM_MOD_CRIT_RANGED_RATING_SHORT = "crit",
	ITEM_MOD_HIT_SPELL_RATING_SHORT = "spellHit",
	ITEM_MOD_CRIT_SPELL_RATING_SHORT = "spellCrit",
	ITEM_MOD_SPELL_POWER_SHORT = "spellPower",
	ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "spellDamage",
	ITEM_MOD_SPELL_HEALING_DONE_SHORT = "healing",
	ITEM_MOD_MANA_REGENERATION_SHORT = "mp5",
	ITEM_MOD_POWER_REGEN0_SHORT = "mp5",
}

-- Tooltip lines (English client) for the "Equip:" effects Classic items use. Checked in order; first match wins.
Specs.TOOLTIP_PATTERNS = {
	{ "damage and healing done by magical spells", "spellPower" },
	{ "healing done by spells", "healing" },
	{ "damage done by %a+ spells", "spellDamage" },
	{ "mana per 5 sec", "mp5" },
	{ "mana every 5 sec", "mp5" },
	{ "chance to hit with spells", "spellHit" },
	{ "critical strike with spells", "spellCrit" },
	{ "chance to hit", "hit" },
	{ "critical strike", "crit" },
	{ "ranged attack power", "rap" },
	{ "attack power", "ap" },
	{ "defense", "defense" },
	{ "chance to dodge", "dodge" },
	{ "chance to parry", "parry" },
	{ "block value", "blockValue" },
	{ "chance to block", "block" },
	{ "^%+%d+ strength", "str" },
	{ "^%+%d+ agility", "agi" },
	{ "^%+%d+ intellect", "int" },
	{ "^%+%d+ spirit", "spirit" },
}

--- Adds the stats found in tooltip lines to stats (a set).
function Specs.StatsFromLines(lines, stats)
	stats = stats or {}
	for _, line in ipairs(lines) do
		local text = type(line) == "string" and line:lower() or ""
		for _, pattern in ipairs(Specs.TOOLTIP_PATTERNS) do
			if text:find(pattern[1]) then
				stats[pattern[2]] = true
				break
			end
		end
	end
	return stats
end

local cache = {}
local scanTooltip

local function TooltipLines(itemID)
	local lines = {}
	if C_TooltipInfo and C_TooltipInfo.GetItemByID then
		local data = C_TooltipInfo.GetItemByID(itemID)
		for _, line in ipairs(data and data.lines or {}) do
			table.insert(lines, line.leftText)
		end
		return lines
	end
	if not scanTooltip then
		scanTooltip = CreateFrame("GameTooltip", "LootRouteScanTooltip", nil, "GameTooltipTemplate")
	end
	scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanTooltip:SetHyperlink("item:" .. itemID)
	for i = 2, scanTooltip:NumLines() do
		local region = _G["LootRouteScanTooltipTextLeft" .. i]
		table.insert(lines, region and region:GetText())
	end
	scanTooltip:Hide()
	return lines
end

--- The item's stats as a set ({ str = true, ... }), or nil while the client hasn't loaded the item.
function Specs.ItemStats(itemID)
	if cache[itemID] then
		return cache[itemID]
	end
	local _, link = ns.GetItemInfo(itemID)
	if not link then
		return nil
	end
	local stats = {}
	local getStats = (C_Item and C_Item.GetItemStats) or GetItemStats
	local raw = getStats and getStats(link)
	for key in pairs(raw or {}) do
		local stat = Specs.STAT_KEYS[key]
		if stat then
			stats[stat] = true
		end
	end
	Specs.StatsFromLines(TooltipLines(itemID), stats)
	cache[itemID] = stats
	return stats
end

---------------------------------------------------------------------------
-- The player's chosen specs
---------------------------------------------------------------------------
--- The specs the player picked in the wizard (a list), for their class.
function Specs.Chosen()
	local classFile = select(2, UnitClass("player"))
	local chosen = {}
	for _, spec in ipairs(Specs.ForClass(classFile)) do
		if ns.char.settings.specs[spec.key] then
			table.insert(chosen, spec)
		end
	end
	return chosen
end

--- Which chosen specs an item suits. Returns the list, or nil while the item's stats are loading.
function Specs.SuitedChosen(itemID, chosen)
	local stats = Specs.ItemStats(itemID)
	if not stats then
		return nil
	end
	local suited = {}
	for _, spec in ipairs(chosen) do
		if Specs.Suits(stats, spec.role) then
			table.insert(suited, spec)
		end
	end
	return suited
end

--- Small badges for the specs an item suits, e.g. "Prot / Ret".
function Specs.Badges(suited)
	local names = {}
	for _, spec in ipairs(suited or {}) do
		table.insert(names, spec.short)
	end
	return table.concat(names, " / ")
end
