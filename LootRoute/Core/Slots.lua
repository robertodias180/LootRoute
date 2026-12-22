local _, ns = ...

local Slots = {}
ns.Slots = Slots

local function Label(globalName, fallback)
	local text = _G[globalName]
	return type(text) == "string" and text or fallback
end

-- The wizard walks these in order, one page each.
Slots.GROUPS = {
	{ key = "head", label = Label("INVTYPE_HEAD", "Head"), equipLocs = { "INVTYPE_HEAD" } },
	{ key = "neck", label = Label("INVTYPE_NECK", "Neck"), equipLocs = { "INVTYPE_NECK" } },
	{ key = "shoulder", label = Label("INVTYPE_SHOULDER", "Shoulder"), equipLocs = { "INVTYPE_SHOULDER" } },
	{ key = "back", label = Label("INVTYPE_CLOAK", "Back"), equipLocs = { "INVTYPE_CLOAK" } },
	{ key = "chest", label = Label("INVTYPE_CHEST", "Chest"), equipLocs = { "INVTYPE_CHEST", "INVTYPE_ROBE" } },
	{ key = "wrist", label = Label("INVTYPE_WRIST", "Wrist"), equipLocs = { "INVTYPE_WRIST" } },
	{ key = "hands", label = Label("INVTYPE_HAND", "Hands"), equipLocs = { "INVTYPE_HAND" } },
	{ key = "waist", label = Label("INVTYPE_WAIST", "Waist"), equipLocs = { "INVTYPE_WAIST" } },
	{ key = "legs", label = Label("INVTYPE_LEGS", "Legs"), equipLocs = { "INVTYPE_LEGS" } },
	{ key = "feet", label = Label("INVTYPE_FEET", "Feet"), equipLocs = { "INVTYPE_FEET" } },
	{ key = "finger", label = Label("INVTYPE_FINGER", "Finger"), equipLocs = { "INVTYPE_FINGER" } },
	{ key = "trinket", label = Label("INVTYPE_TRINKET", "Trinket"), equipLocs = { "INVTYPE_TRINKET" } },
	{
		key = "mainhand",
		label = Label("MAINHANDSLOT", "Main Hand"),
		equipLocs = { "INVTYPE_WEAPON", "INVTYPE_2HWEAPON", "INVTYPE_WEAPONMAINHAND" },
	},
	{
		key = "offhand",
		label = Label("SECONDARYHANDSLOT", "Off Hand"),
		equipLocs = { "INVTYPE_WEAPONOFFHAND", "INVTYPE_SHIELD", "INVTYPE_HOLDABLE" },
	},
	{
		key = "ranged",
		label = Label("RANGEDSLOT", "Ranged"),
		equipLocs = { "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC" },
	},
}

Slots.byEquipLoc = {}
for _, group in ipairs(Slots.GROUPS) do
	for _, loc in ipairs(group.equipLocs) do
		Slots.byEquipLoc[loc] = group
	end
end

local ARMOR, WEAPON = 4, 2

-- Item subclasses each class can use (Classic rules). Armor 0 (rings, necks, trinkets) and cloaks are always fine.
-- Armor: 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield, 7 libram, 8 idol, 9 totem.
-- Weapon: 0 1H axe, 1 2H axe, 2 bow, 3 gun, 4 1H mace, 5 2H mace, 6 polearm, 7 1H sword, 8 2H sword,
-- 10 staff, 13 fist, 14 misc, 15 dagger, 16 thrown, 18 crossbow, 19 wand.
local function Set(list)
	local out = {}
	for _, value in ipairs(list) do
		out[value] = true
	end
	return out
end

Slots.PROFICIENCY = {
	WARRIOR = { armor = Set({ 1, 2, 3, 4, 6 }), weapon = Set({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }) },
	PALADIN = { armor = Set({ 1, 2, 3, 4, 6, 7 }), weapon = Set({ 0, 1, 4, 5, 6, 7, 8 }) },
	HUNTER = { armor = Set({ 1, 2, 3 }), weapon = Set({ 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 }) },
	ROGUE = { armor = Set({ 1, 2 }), weapon = Set({ 2, 3, 4, 7, 13, 15, 16, 18 }) },
	PRIEST = { armor = Set({ 1 }), weapon = Set({ 4, 10, 15, 19 }) },
	SHAMAN = { armor = Set({ 1, 2, 3, 6, 9 }), weapon = Set({ 0, 1, 4, 5, 10, 13, 15 }) },
	MAGE = { armor = Set({ 1 }), weapon = Set({ 7, 10, 15, 19 }) },
	WARLOCK = { armor = Set({ 1 }), weapon = Set({ 7, 10, 15, 19 }) },
	DRUID = { armor = Set({ 1, 2, 8 }), weapon = Set({ 4, 5, 10, 13, 15 }) },
}

--- Can this class equip an item of this kind? Unknown classes (in case Forever adds one) allow everything.
function Slots.CanUse(classFile, equipLoc, classID, subclassID)
	local rules = Slots.PROFICIENCY[classFile]
	if not rules then
		return true
	end
	if classID == ARMOR then
		return subclassID == 0 or equipLoc == "INVTYPE_CLOAK" or rules.armor[subclassID] == true
	elseif classID == WEAPON then
		return subclassID == 14 or rules.weapon[subclassID] == true
	end
	return true
end

--- Instant (no server round trip) info: the slot group, and whether the player's class can use it.
function Slots.Classify(itemID, classFile)
	if not C_Item or not C_Item.GetItemInfoInstant then
		return nil
	end
	local id, _, _, equipLoc, icon, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
	if not id then
		return nil
	end
	local group = Slots.byEquipLoc[equipLoc]
	return group, group ~= nil and Slots.CanUse(classFile, equipLoc, classID, subclassID), icon
end
