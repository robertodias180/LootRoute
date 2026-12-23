local _, ns = ...

-- Reads AtlasLoot's loot tables at runtime and builds an index: item ID -> where it comes from.
-- We never copy AtlasLoot's data; we read whatever version the player has installed (AtlasLoot Forever).
local Sources = {}
ns.Sources = Sources

local DUNGEONS_MODULE = "AtlasLootClassic_DungeonsAndRaids"
-- Used only when AtlasLoot can't tell us its own module list.
local FALLBACK_MODULES = {
	DUNGEONS_MODULE,
	"AtlasLootClassic_Factions",
	"AtlasLootClassic_Collections",
}
local EMPTY = {}

Sources.state = "idle" -- idle, loading, ready, missing
Sources.index = {}     -- [itemID] = { source, ... }
Sources.places = {}    -- [placeKey] = place
Sources.sets = {}      -- { { name, setID, items = { itemID, ... } }, ... }
local waiting = {}

function Sources:Reset()
	self.state = "idle"
	self.index = {}
	self.places = {}
	self.sets = {}
end

function Sources:Get(itemID)
	return self.index[itemID] or EMPTY
end

--- Sources to use for the route. An item with no source of its own that is upgraded from another item
--- (a tier 0.5 piece from its tier 0 piece) uses that item's sources, marked with via = the base item.
--- The upgrade quest is only offered to the set's own class, so other classes get no sources for it.
function Sources:GetRouteSources(itemID, classFile)
	local own = self:Get(itemID)
	if #own > 0 then
		return own
	end
	local base = ns.Sets and ns.Sets.upgradeOf[itemID]
	if not base then
		return own
	end
	classFile = classFile or (UnitClass and select(2, UnitClass("player")))
	if ns.Sets:IsOtherClass(itemID, classFile) then
		return own
	end
	local upgradePhase = ns.Sets:UpgradePhase(itemID)
	if upgradePhase and upgradePhase > Sources.CurrentPhase() then
		return own -- the upgrade quests aren't out yet
	end
	local out = {}
	for _, source in ipairs(self:Get(base)) do
		local copy = {}
		for key, value in pairs(source) do
			copy[key] = value
		end
		copy.via = base
		table.insert(out, copy)
	end
	return out
end

function Sources:StateText()
	if self.state == "ready" then
		local items, places = 0, 0
		for _ in pairs(self.index) do
			items = items + 1
		end
		for _ in pairs(self.places) do
			places = places + 1
		end
		local bis = ns.Bis and ns.Bis.count or 0
		return ("read %d items from %d places in AtlasLoot%s."):format(items, places,
			bis > 0 and (", and %d BiS lists"):format(bis) or "")
	elseif self.state == "missing" then
		return "AtlasLoot is not installed or not enabled. LootRoute needs it for item sources."
	elseif self.state == "nodata" then
		return "AtlasLoot's Dungeons & Raids module is missing or disabled. Enable it in the AddOns list."
	end
	return "reading AtlasLoot..."
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function SafeCall(func, ...)
	if type(func) ~= "function" then
		return nil
	end
	local results = { pcall(func, ...) }
	if not results[1] then
		return nil
	end
	return unpack(results, 2)
end

local function Locale(AL, key)
	local locales = AL.Locales
	local text = type(locales) == "table" and rawget(locales, key) or nil
	return text or key
end

local function PlayerFaction()
	local faction = UnitFactionGroup and UnitFactionGroup("player")
	return type(faction) == "string" and faction:lower() or nil
end

-- Addon list helpers (C_AddOns on new clients, globals on old ones).
local function AddOnAPI(name)
	return (C_AddOns and C_AddOns[name]) or _G[name]
end

local function AddOnNames()
	local names = {}
	local getNum, getInfo = AddOnAPI("GetNumAddOns"), AddOnAPI("GetAddOnInfo")
	if not getNum or not getInfo then
		return names
	end
	for i = 1, SafeCall(getNum) or 0 do
		local name = SafeCall(getInfo, i)
		if type(name) == "string" then
			table.insert(names, name)
		end
	end
	return names
end
Sources.AddOnNames = AddOnNames

-- AtlasLoot addons that hold loot tables (not the core, options or tooltip addons).
local NOT_LOOT = { "Options", "ToolTip", "Tooltip", "Maps", "Crafting", "PvP" }
function Sources.IsLootAddOn(name)
	if type(name) ~= "string" or not name:find("^AtlasLoot") or not name:find("_") then
		return false
	end
	for _, word in ipairs(NOT_LOOT) do
		if name:find(word, 1, true) then
			return false
		end
	end
	return true
end

-- The modules (addon folders) AtlasLoot keeps loot in: AtlasLoot's own list, every AtlasLoot loot addon in the
-- addon list, and whatever is already in AtlasLoot's item database.
function Sources.ModuleNames(AL)
	local names, seen = {}, {}
	local function Add(name)
		if type(name) == "string" and not seen[name] then
			seen[name] = true
			table.insert(names, name)
		end
	end
	local list = AL.Loader and SafeCall(AL.Loader.GetLootModuleList, AL.Loader)
	if type(list) == "table" then
		for _, entry in ipairs(list.module or EMPTY) do
			Add(entry.addonName)
		end
		for _, entry in ipairs(list.custom or EMPTY) do
			Add(entry.addonName)
		end
	end
	for _, name in ipairs(AddOnNames()) do
		if Sources.IsLootAddOn(name) then
			Add(name)
		end
	end
	local storage = AL.ItemDB and rawget(AL.ItemDB, "Storage")
	if type(storage) == "table" then
		for name in pairs(storage) do
			Add(name)
		end
	end
	if #names == 0 then
		for _, name in ipairs(FALLBACK_MODULES) do
			Add(name)
		end
	end
	return names
end

-- Loads a module: through AtlasLoot's loader, or straight from the addon list if the loader didn't.
function Sources.LoadModule(AL, module)
	if AL.Loader and type(AL.Loader.LoadModule) == "function" then
		pcall(AL.Loader.LoadModule, AL.Loader, module)
	end
	local isLoaded, load = AddOnAPI("IsAddOnLoaded"), AddOnAPI("LoadAddOn")
	if isLoaded and load and not SafeCall(isLoaded, module) then
		pcall(load, module)
	end
end

-- Modules whose tables are not places you farm (they are still read for item sets).
local NOT_PLACES = { "Crafting", "PvP", "Collections", "BiS", "BestInSlot" }
local function IsPlaceModule(module)
	if module:find("DungeonsAndRaids", 1, true) then
		return true
	end
	for _, word in ipairs(NOT_PLACES) do
		if module:find(word, 1, true) then
			return false
		end
	end
	return not module:find("Factions", 1, true)
end

-- What kind of place a content table is. nil means "not a source we route to" (crafting, PvP, collections...).
function Sources.ClassifyContent(AL, module, key, content)
	if content.IgnoreAsSource then
		return nil
	end
	if content.FactionID then
		return "faction"
	end
	if not IsPlaceModule(module) and not content.InstanceID then
		return nil
	end
	local typeName = SafeCall(content.GetContentType, content)
	typeName = type(typeName) == "string" and typeName or ""
	if key == "WorldBosses" or typeName == Locale(AL, "World Bosses") then
		return "raid", true
	end
	if typeName == Locale(AL, "20 Raids") or typeName == Locale(AL, "40 Raids") or typeName:lower():find("raid") then
		return "raid"
	end
	return "dungeon"
end

-- Item IDs in one AtlasLoot row: { position, itemID [, itemID2] , ... }. Non-numbers are icons/markers.
local function RowItems(row)
	local a, b = row[2], row[3]
	return type(a) == "number" and a > 0 and a or nil, type(b) == "number" and b > 0 and b or nil
end

-- Reputation rows start with a marker like "f529rep8" (faction 529, standing 8 = Exalted).
local function RowStanding(row)
	local marker = row[2]
	if type(marker) ~= "string" then
		return nil
	end
	local standing = marker:match("^f%d+rep(%d+)$")
	return standing and tonumber(standing) or nil
end

-- A boss's npc IDs as a set (AtlasLoot gives one ID or a list), for counting kills.
local function NpcSet(npcID)
	local list = type(npcID) == "table" and npcID or { npcID }
	local set
	for _, id in ipairs(list) do
		if type(id) == "number" then
			set = set or {}
			set[id] = true
		end
	end
	return set
end

local function DropRate(AL, npcID, itemID)
	local droprate = AL.Data and AL.Data.Droprate
	if not droprate or not npcID then
		return nil
	end
	local best
	local npcs = type(npcID) == "table" and npcID or { npcID }
	for _, npc in ipairs(npcs) do
		local rate = SafeCall(droprate.GetData, droprate, npc, itemID)
		if type(rate) == "number" and (not best or rate > best) then
			best = rate
		end
	end
	return best
end

-- WoW: Forever's content by phase (Blizzard calls them seasons; it numbers nothing, unlike Classic). Every
-- 5-player dungeon is open from launch with all its bosses (Dire Maul, UBRS, Scholomance and Stratholme too), so only
-- raids are listed. Raid names are matched against AtlasLoot's name and key, lower case without spaces or quotes.
-- World bosses (Azuregos, Kazzak...) haven't been confirmed, so they stay hidden until "show everything".
Sources.PHASES = {
	{ label = "the 3 raids of December 2026", raids = { "barrowdeeps", "hyjal", "onyxia" } },
}
Sources.ALL_PHASES = 9 -- "show everything": raids not announced yet, world bosses, tier 0.5 upgrades

-- The phase LootRoute shows (see Sources.PHASES). AtlasLoot's own phases are Classic's, so they aren't used.
function Sources.CurrentPhase()
	return ns.db and tonumber(ns.db.phase) or Sources.ALL_PHASES
end

local function Squash(text)
	return (tostring(text or ""):lower():gsub("[^%a]", ""))
end

--- Is a place open in this phase? Dungeons and factions always are; raids only once listed in Sources.PHASES.
function Sources.PlaceOpen(place, phase)
	phase = phase or Sources.CurrentPhase()
	if place.kind ~= "raid" or phase > #Sources.PHASES then
		return true
	end
	if place.worldBoss then
		return false
	end
	local text = Squash(place.name) .. " " .. Squash(place.contentKey)
	for index = 1, math.min(phase, #Sources.PHASES) do
		for _, raid in ipairs(Sources.PHASES[index].raids) do
			if text:find(raid, 1, true) then
				return true
			end
		end
	end
	return false
end

--- Marks places not out yet as not available. Called after reading and when the phase setting changes.
function Sources:ApplyPhase()
	local current = Sources.CurrentPhase()
	for _, place in pairs(self.places) do
		place.available = Sources.PlaceOpen(place, current)
	end
end

--- Changes the phase setting (also /lr phase N) and refreshes the windows.
function Sources:SetPhase(phase)
	if not ns.db or not tonumber(phase) then
		return
	end
	ns.db.phase = math.max(math.floor(tonumber(phase)), 1)
	self:ApplyPhase()
	ns:Fire("WISHLIST_CHANGED")
end

--- What a phase number shows, for the setup page and /lr phase.
function Sources.PhaseText(phase)
	phase = phase or Sources.CurrentPhase()
	if phase > #Sources.PHASES then
		return "everything, even content not out yet"
	end
	return "every dungeon and " .. Sources.PHASES[phase].label
end

--- Is an item out in the current phase? (Only set upgrades are gated here; drops go by their place.)
function Sources:ItemAvailable(itemID)
	local upgradePhase = ns.Sets and ns.Sets.upgradeOf[itemID] and ns.Sets:UpgradePhase(itemID)
	return not upgradePhase or upgradePhase <= Sources.CurrentPhase()
end

---------------------------------------------------------------------------
-- Walking the item tables
---------------------------------------------------------------------------
-- Calls visit(rows, tableType) for every loot table of one boss row, once per difficulty that applies to us.
local function ForEachLootTable(AL, data, module, contentKey, bossIndex, boss, visit)
	local itemDB = AL.ItemDB
	local faction = PlayerFaction()
	local other = faction == "alliance" and "horde" or faction == "horde" and "alliance" or nil
	local function Read(dif)
		local rows, tableType = SafeCall(itemDB.GetItemTable, itemDB, module, contentKey, bossIndex, dif)
		if type(rows) == "table" then
			visit(rows, type(tableType) == "table" and tableType[1] or nil)
		end
	end
	if boss.link then
		Read(1)
		return
	end
	local difficulties = SafeCall(data.GetDifficultys, data) or EMPTY
	local count = math.max(#difficulties, 1)
	for dif = 1, count do
		if boss[dif] ~= nil then
			local uniqueName = SafeCall(data.GetDifficultyUName, data, dif)
			if not other or uniqueName ~= other then
				Read(dif)
			end
		end
	end
end

function Sources:AddSource(itemID, source)
	local list = self.index[itemID]
	if not list then
		list = {}
		self.index[itemID] = list
	end
	-- Same item, place and boss seen on another difficulty: keep one entry with the best known rate.
	for _, existing in ipairs(list) do
		if existing.place == source.place and existing.boss == source.boss and existing.kind == source.kind then
			if source.rate and (not existing.rate or source.rate > existing.rate) then
				existing.rate = source.rate
			end
			if source.standing and (not existing.standing or source.standing < existing.standing) then
				existing.standing = source.standing
			end
			return
		end
	end
	table.insert(list, source)
end

function Sources:WalkContent(AL, data, module, contentKey, content)
	if type(content) ~= "table" or type(content.items) ~= "table" then
		return
	end
	-- Content for a newer game version (e.g. TBC tables) never applies here.
	local current = AL.CURRENT_VERSION_NUM
	if type(current) == "number" and type(content.gameVersion) == "number" and content.gameVersion > current then
		return
	end
	local kind, worldBoss = Sources.ClassifyContent(AL, module, contentKey, content)
	local name = SafeCall(content.GetName, content, true) or content.name or contentKey

	if not kind then
		self:CollectSets(AL, data, module, contentKey, content)
		return
	end

	local levels = type(content.LevelRange) == "table" and content.LevelRange or EMPTY
	local place = {
		key = module .. ":" .. contentKey,
		contentKey = contentKey,
		name = name,
		kind = kind,
		worldBoss = worldBoss or nil,
		instanceID = content.InstanceID,
		factionID = content.FactionID,
		levelMin = levels[1],
		levelMax = levels[3],
	}
	self.places[place.key] = place

	for bossIndex, boss in ipairs(content.items) do
		if type(boss) == "table" then
			local bossName = boss.name or SafeCall(content.GetNameForItemTable, content, bossIndex, true) or "?"
			ForEachLootTable(AL, data, module, contentKey, bossIndex, boss, function(rows, tableType)
				if tableType == "Set" then
					return -- set pages list set IDs; their pieces are on the bosses already
				end
				local standing = nil
				for _, row in ipairs(rows) do
					if type(row) == "table" then
						standing = RowStanding(row) or standing
						for _, itemID in ipairs({ RowItems(row) }) do
							if kind == "faction" then
								-- Rows without a standing marker (e.g. Darkmoon Faire tickets) aren't reputation rewards.
								if standing then
									self:AddSource(itemID, { kind = "rep", place = place, boss = bossName, standing = standing })
								end
							else
								self:AddSource(itemID, {
									kind = "drop",
									place = place,
									boss = bossName,
									trash = boss.ExtraList and true or nil,
									rate = DropRate(AL, boss.npcID, itemID),
									npcs = NpcSet(boss.npcID),
								})
							end
						end
					end
				end
			end)
		end
	end
end

-- Tier and dungeon sets from the Collections module, so the wishlist can add a whole set at once.
function Sources:CollectSets(AL, data, module, contentKey, content)
	local itemSet = AL.Data and AL.Data.ItemSet
	if not itemSet or type(itemSet.GetSetItems) ~= "function" then
		return
	end
	local groupName = SafeCall(content.GetName, content, true) or contentKey
	for bossIndex, boss in ipairs(content.items) do
		if type(boss) == "table" then
			ForEachLootTable(AL, data, module, contentKey, bossIndex, boss, function(rows, tableType)
				if tableType ~= "Set" then
					return
				end
				for _, row in ipairs(rows) do
					local setID = type(row) == "table" and row[2]
					local items = type(setID) == "number" and SafeCall(itemSet.GetSetItems, setID)
					if type(items) == "table" and #items > 0 then
						table.insert(self.sets, {
							setID = setID,
							group = groupName,
							page = boss.name,
							name = SafeCall(itemSet.GetSetName, setID) or ("Set " .. setID),
							items = items,
						})
					end
				end
			end)
		end
	end
end

function Sources:Walk(AL, modules)
	self.index, self.places, self.sets = {}, {}, {}
	for _, module in ipairs(modules) do
		local data = SafeCall(AL.ItemDB.Get, AL.ItemDB, module)
		if type(data) == "table" then
			for contentKey, content in pairs(data) do
				if type(contentKey) == "string" and type(content) == "table" and content.items then
					local ok, err = pcall(self.WalkContent, self, AL, data, module, contentKey, content)
					if not ok and ns.debug then
						ns:Print("could not read", module, contentKey, err)
					end
				end
			end
		end
	end
	-- Ready once we found at least one dungeon or raid, whatever the module is called.
	local foundDungeons = false
	for _, place in pairs(self.places) do
		if place.kind == "dungeon" or place.kind == "raid" then
			foundDungeons = true
			break
		end
	end
	table.sort(self.sets, function(a, b)
		if a.group ~= b.group then
			return a.group < b.group
		end
		return a.name < b.name
	end)
	self:ApplyPhase()
	if ns.Bis then
		ns.Bis:Build(AL)
	end
	if ns.Sets then
		ns.Sets:Build(self.sets, function(itemID)
			local group = ns.Slots.Classify(itemID)
			return group and group.key or nil
		end)
	end
	return foundDungeons
end

---------------------------------------------------------------------------
-- Loading
---------------------------------------------------------------------------
local function Finish(state)
	Sources.state = state
	local callbacks = waiting
	waiting = {}
	for _, callback in ipairs(callbacks) do
		callback(state)
	end
	ns:Fire("SOURCES_READY", state)
end

--- Reads AtlasLoot (loading its modules if needed), then calls callback(state). Safe to call often.
function Sources:Build(callback)
	if self.state == "ready" or self.state == "missing" then
		if callback then
			callback(self.state)
		end
		return
	end
	if callback then
		table.insert(waiting, callback)
	end
	if self.state == "loading" then
		return
	end
	local AL = _G.AtlasLoot
	if type(AL) ~= "table" or type(AL.ItemDB) ~= "table" then
		Finish("missing")
		return
	end
	self.state = "loading"
	-- AtlasLoot refuses to load its modules in combat; wait for it to end.
	if InCombatLockdown() then
		ns.events:RegisterEvent("PLAYER_REGEN_ENABLED")
		self.waitingForCombat = true
		return
	end
	for _, module in ipairs(Sources.ModuleNames(AL)) do
		Sources.LoadModule(AL, module)
	end
	-- Modules finish loading within the frame; read them on the next one.
	C_Timer.After(0, function()
		local found = self:Walk(AL, Sources.ModuleNames(AL))
		Finish(found and "ready" or "nodata")
		if not found then
			self.state = "idle" -- let a later call try again (e.g. after enabling the module)
		end
	end)
end

ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if Sources.waitingForCombat then
		Sources.waitingForCombat = nil
		ns.events:UnregisterEvent("PLAYER_REGEN_ENABLED")
		Sources.state = "idle"
		Sources:Build()
	end
end)
ns.events:UnregisterEvent("PLAYER_REGEN_ENABLED")

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
local STANDING_FALLBACK = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }

function Sources.StandingName(standing)
	if not standing then
		return "?"
	end
	return _G["FACTION_STANDING_LABEL" .. standing] or STANDING_FALLBACK[standing] or tostring(standing)
end

function Sources.RateText(rate)
	if not rate then
		return "?%"
	end
	if rate >= 10 then
		return ("%d%%"):format(rate + 0.5)
	end
	return ("%.1f%%"):format(rate)
end

function Sources:Describe(source)
	if source.kind == "rep" then
		return ("%s: %s"):format(source.place.name, Sources.StandingName(source.standing))
	end
	return ("%s - %s (%s)"):format(source.place.name, source.boss, Sources.RateText(source.rate))
end
