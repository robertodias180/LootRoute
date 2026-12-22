local _, ns = ...

-- Tags set pieces ("Paladin T0.5") and links each tier 0.5 piece to the tier 0 piece it is upgraded from.
-- AtlasLoot knows which items form a set, but not which class a dungeon set is meant for (anyone can wear them),
-- so the class and tier of the Classic sets are listed here by their (Blizzard) item set ID.
local Sets = {}
ns.Sets = Sets

local function Tier(tier, classes)
	local out = {}
	for setID, classFile in pairs(classes) do
		out[setID] = { tier = tier, classFile = classFile }
	end
	return out
end

Sets.KNOWN = {}
for _, group in ipairs({
	Tier("T0", { [181] = "MAGE", [182] = "PRIEST", [183] = "WARLOCK", [184] = "ROGUE", [185] = "DRUID",
		[186] = "HUNTER", [187] = "SHAMAN", [188] = "PALADIN", [189] = "WARRIOR" }),
	Tier("T0.5", { [511] = "WARRIOR", [512] = "ROGUE", [513] = "DRUID", [514] = "PRIEST", [515] = "HUNTER",
		[516] = "PALADIN", [517] = "MAGE", [518] = "WARLOCK", [519] = "SHAMAN" }),
	Tier("T1", { [201] = "MAGE", [202] = "PRIEST", [203] = "WARLOCK", [204] = "ROGUE", [205] = "DRUID",
		[206] = "HUNTER", [207] = "SHAMAN", [208] = "PALADIN", [209] = "WARRIOR" }),
	Tier("T2", { [210] = "MAGE", [211] = "PRIEST", [212] = "WARLOCK", [213] = "ROGUE", [214] = "DRUID",
		[215] = "HUNTER", [216] = "SHAMAN", [217] = "PALADIN", [218] = "WARRIOR" }),
	Tier("T2.5", { [493] = "DRUID", [496] = "WARRIOR", [497] = "ROGUE", [499] = "WARLOCK", [501] = "SHAMAN",
		[503] = "MAGE", [505] = "PALADIN", [507] = "PRIEST", [509] = "HUNTER" }),
	Tier("T3", { [521] = "DRUID", [523] = "WARRIOR", [524] = "ROGUE", [525] = "PRIEST", [526] = "MAGE",
		[527] = "SHAMAN", [528] = "PALADIN", [529] = "WARLOCK", [530] = "HUNTER" }),
}) do
	for setID, info in pairs(group) do
		Sets.KNOWN[setID] = info
	end
end

-- Tier 0.5 pieces come from an upgrade quest that takes the tier 0 piece of the same slot.
Sets.UPGRADES_FROM = { ["T0.5"] = "T0" }
-- The phase the upgrade quests come out. WoW: Forever hasn't announced the tier 0.5 quests, so only phase 9
-- ("show everything", Sources.ALL_PHASES) shows them.
Sets.UPGRADE_PHASE = { ["T0.5"] = 9 }

Sets.byItem = {}     -- [itemID] = { setID, name, tier, classFile }
Sets.upgradeOf = {}  -- [T0.5 itemID] = T0 itemID

--- A tier label for sets we don't know by ID, from AtlasLoot's page name ("Tier 1 Sets", "Dungeon Set 2").
function Sets.TierFromPageName(pageName)
	if type(pageName) ~= "string" then
		return nil
	end
	local tier = pageName:match("Tier%s+([%d%.]+)")
	if tier then
		return "T" .. tier
	end
	local dungeonSet = tonumber(pageName:match("Dungeon Set%s+(%d+)"))
	if dungeonSet then
		return ({ "T0", "T0.5" })[dungeonSet] or ("D" .. dungeonSet)
	end
	return nil
end

--- Builds the item -> set lookups. slotOf(itemID) returns a slot key (used to pair T0 and T0.5 pieces).
function Sets:Build(sets, slotOf)
	self.byItem, self.upgradeOf = {}, {}
	local byTierClass = {}
	for _, set in ipairs(sets) do
		local known = Sets.KNOWN[set.setID]
		local info = {
			setID = set.setID,
			name = set.name,
			tier = known and known.tier or Sets.TierFromPageName(set.page),
			classFile = known and known.classFile or nil,
		}
		for _, itemID in ipairs(set.items) do
			if not self.byItem[itemID] then
				self.byItem[itemID] = info
			end
		end
		if info.tier and info.classFile then
			byTierClass[info.tier .. ":" .. info.classFile] = set
		end
	end
	for key, set in pairs(byTierClass) do
		local tier, classFile = key:match("^(.-):(.+)$")
		local fromTier = Sets.UPGRADES_FROM[tier]
		local base = fromTier and byTierClass[fromTier .. ":" .. classFile]
		if base then
			local baseBySlot = {}
			for _, itemID in ipairs(base.items) do
				local slot = slotOf(itemID)
				if slot then
					baseBySlot[slot] = itemID
				end
			end
			for _, itemID in ipairs(set.items) do
				local slot = slotOf(itemID)
				if slot and baseBySlot[slot] then
					self.upgradeOf[itemID] = baseBySlot[slot]
				end
			end
		end
	end
end

--- The phase an upgraded piece's quest comes out, or nil if the item isn't an upgrade.
function Sets:UpgradePhase(itemID)
	local info = self.upgradeOf[itemID] and self.byItem[itemID]
	return info and Sets.UPGRADE_PHASE[info.tier] or nil
end

function Sets:Info(itemID)
	return self.byItem[itemID]
end

local function ClassName(classFile)
	local names = _G.LOCALIZED_CLASS_NAMES_MALE
	local name = type(names) == "table" and names[classFile]
	return name or (classFile:sub(1, 1) .. classFile:sub(2):lower())
end

local function ClassColor(classFile)
	local colors = _G.RAID_CLASS_COLORS
	local color = type(colors) == "table" and colors[classFile]
	return color and color.colorStr and ("|c" .. color.colorStr) or "|cffffd100"
end

--- Short coloured tag, e.g. "Paladin T0.5" in paladin pink. nil if the item is not in a set.
function Sets:Tag(itemID)
	local info = self.byItem[itemID]
	if not info then
		return nil
	end
	if info.classFile and info.tier then
		return ClassColor(info.classFile) .. ClassName(info.classFile) .. " " .. info.tier .. "|r"
	elseif info.tier then
		return "|cffffd100" .. info.tier .. " set|r"
	end
	return "|cffffd100Set|r"
end

--- Is this a class set piece meant for another class? (Dungeon sets can be worn by anyone.)
function Sets:IsOtherClass(itemID, classFile)
	local info = self.byItem[itemID]
	return info ~= nil and info.classFile ~= nil and info.classFile ~= classFile
end
