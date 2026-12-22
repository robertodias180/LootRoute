-- Runs the reader against AtlasLoot's real code and data files (skipped when they aren't available).
-- ATLASLOOT_DIR must point at a folder that contains AtlasLootClassic, AtlasLootClassic_DungeonsAndRaids, ...
-- e.g. a copy of your game's Interface/AddOns, or tests/fixtures (see tests/fetch_upstream.sh).
local T = ...
local ns = T.ns

local dir = os.getenv("ATLASLOOT_DIR") or "tests/fixtures"
local probe = io.open(dir .. "/AtlasLootClassic/ItemDB/ItemDB.lua", "r")
if not probe then
	print("  skip (no AtlasLoot at " .. dir .. ")")
	return
end
probe:close()

local function Exists(path)
	local file = io.open(path, "r")
	if file then
		file:close()
		return true
	end
	return false
end

-- Minimal AtlasLoot core: the real ItemDB, Droprate and ItemSet, with stubs for the GUI-side parts.
local function Locales()
	return setmetatable({}, { __index = function(_, key) return key end })
end
local private = {}
_G.ATLASLOOT_IT_AMOUNT1, _G.ATLASLOOT_IT_AMOUNT2 = "amount1", "amount2"
_G.ATLASLOOT_IT_ALLIANCE, _G.ATLASLOOT_IT_HORDE = "alliance", "horde"
setmetatable(_G, { __index = function(_, key)
	if type(key) == "string" and key:match("^ATLASLOOT_.*_COLOR$") then
		return { 1, 1, 1, 1 }
	end
end })
_G.AtlasLoot = {
	Locales = Locales(),
	IngameLocales = Locales(),
	Data = {
		AutoSelect = { AddInstanceTable = function() end },
		ContentPhase = { IsActive = function() return true end, GetForItemID = function() end },
	},
	Loader = { IsMapsModuleAviable = function() return false end },
	ReturnForGameVersion = function(classic) return classic end,
	DIFFICULTY = {},
	CLASSIC_VERSION_NUM = 1,
	BC_VERSION_NUM = 2,
	WRATH_VERSION_NUM = 3,
	GAME_VERSION_TEXTURES = {},
	IsClassic = function() return true end,
	Button = { CreateFormatTable = function(_, tab) return tab end },
	AddInitFunc = function() end,
	GetColoredClassNames = function() return {} end,
	GetRetByFaction = function(_, horde, alliance) return alliance or horde end,
	GetGameVersionDataTable = function()
		local useTable = {}
		local dataTable = setmetatable({}, { __newindex = function(_, _, value)
			for k, v in pairs(value) do
				useTable[k] = v
			end
		end })
		return useTable, dataTable
	end,
}
private.IS_CLASSIC = true
-- AtlasLoot:GameVersion_GE(version, ret, retFalse) and friends, as Init.lua defines them (game version 1 = Classic).
for suffix, compare in pairs({
	EQ = function(a, b) return a == b end, NE = function(a, b) return a ~= b end,
	GT = function(a, b) return a > b end, LT = function(a, b) return a < b end,
	GE = function(a, b) return a >= b end, LE = function(a, b) return a <= b end,
}) do
	AtlasLoot["GameVersion_" .. suffix] = function(_, version, ret, retFalse)
		if compare(1, version) then
			return ret or true
		end
		return retFalse
	end
end
_G.GetItemIcon = function() return 134400 end
_G.GetSpellTexture = function() return 134400 end
_G.GetItemSetInfo = function(id) return "Set " .. id end
-- Most instance names come from the game's area table; outside the game they become "Area <id>".
_G.GetFactionInfoByID = function(id) return "Faction " .. id end
_G.C_Map = { GetAreaInfo = function(id) return "Area " .. id end }

-- AtlasLoot's files are third-party code: run them without file, OS or loader access.
local BLOCKED = { io = true, os = true, loadfile = true, dofile = true, require = true, load = true,
	loadstring = true, package = true, debug = true, getfenv = true, setfenv = true, module = true }
local sandbox = setmetatable({}, { __index = function(_, key)
	if BLOCKED[key] then
		return nil
	end
	return _G[key]
end })
sandbox._G = sandbox
sandbox.getfenv = function() return sandbox end

local function Load(path, addonName)
	local chunk = assert(loadfile(path))
	setfenv(chunk, sandbox)
	chunk(addonName, private)
end

-- The Lua files a module's .toc loads, in order. Prefers the Forever .toc when there is one.
local function TocFiles(module)
	for _, toc in ipairs({ module .. "_Forever.toc", module .. ".toc" }) do
		local file = io.open(dir .. "/" .. module .. "/" .. toc, "r")
		if file then
			local files = {}
			for line in file:lines() do
				line = line:gsub("\r", ""):gsub("^%s+", ""):gsub("%s+$", "")
				if not line:match("^#") and line:match("%.lua$") then
					table.insert(files, (line:gsub("\\", "/")))
				end
			end
			file:close()
			return files, toc
		end
	end
	return {}, nil
end

local core = dir .. "/AtlasLootClassic/"
Load(core .. "ItemDB/ItemDB.lua", "AtlasLootClassic")
Load(core .. "Data/Droprate.lua", "AtlasLootClassic")
local okSets, setErr = pcall(Load, core .. "Data/ItemSet.lua", "AtlasLootClassic")
if not okSets then
	print("  note: ItemSet.lua did not load outside the game (" .. tostring(setErr) .. ")")
end

-- The data modules. Each one may have a plain and a "_Forever"/"_Vanilla" data file; load what exists.
local modules = { "AtlasLootClassic_DungeonsAndRaids", "AtlasLootClassic_Factions", "AtlasLootClassic_Collections" }
for _, module in ipairs(modules) do
	local files, toc = TocFiles(module)
	print(("       %s: %s"):format(module, toc and (toc .. " -> " .. table.concat(files, ", ")) or "no .toc"))
	for _, file in ipairs(files) do
		local path = dir .. "/" .. module .. "/" .. file
		if Exists(path) then
			local ok, err = pcall(Load, path, module)
			if not ok then
				print(("  note: %s/%s failed to load: %s"):format(module, file, tostring(err)))
			end
		end
	end
end

AtlasLoot.Loader.GetLootModuleList = function()
	local list = { module = {}, custom = {} }
	for _, module in ipairs(modules) do
		table.insert(list.module, { addonName = module })
	end
	return list
end
AtlasLoot.Loader.LoadModule = function() return true end

local Sources = ns.Sources
Sources:Reset()
local state
Sources:Build(function(s) state = s end)
T.stubs.RunTimers()

T.test("real AtlasLoot: builds the index", function()
	T.eq(state, "ready")
	local items, places = 0, 0
	for _ in pairs(Sources.index) do
		items = items + 1
	end
	local kinds = {}
	for _, place in pairs(Sources.places) do
		places = places + 1
		kinds[place.kind] = (kinds[place.kind] or 0) + 1
	end
	print(("       %d items, %d places (dungeons %d, raids %d, factions %d), %d sets"):format(items, places,
		kinds.dungeon or 0, kinds.raid or 0, kinds.faction or 0, #Sources.sets))
	T.ok(items > 1000, "expected thousands of items")
	T.ok((kinds.dungeon or 0) >= 20, "expected 20+ dungeons")
	T.ok((kinds.raid or 0) >= 5, "expected 5+ raids")
	T.ok((kinds.faction or 0) >= 5, "expected 5+ factions")
end)

local function Find(itemID, contentKey)
	for _, source in ipairs(Sources:Get(itemID)) do
		if source.place.contentKey == contentKey then
			return source
		end
	end
end

T.test("real AtlasLoot: Cobrahn's Grasp drops from Lord Cobrahn in Wailing Caverns with a drop rate", function()
	local source = Find(6460, "WailingCaverns")
	T.ok(source, "no Wailing Caverns source")
	T.eq(source.boss, "Lord Cobrahn")
	T.eq(source.place.kind, "dungeon")
	T.ok(type(source.rate) == "number" and source.rate > 0, "no drop rate")
	print(("       Cobrahn's Grasp: %s%%"):format(tostring(source.rate)))
end)

T.test("real AtlasLoot: Molten Core is a raid", function()
	local found
	for _, place in pairs(Sources.places) do
		if place.contentKey == "MoltenCore" then
			found = place
		end
	end
	T.ok(found, "no Molten Core")
	T.eq(found.kind, "raid")
end)

T.test("real AtlasLoot: Chromatic Mantle of the Dawn is an Argent Dawn Exalted reward", function()
	local list = Sources:Get(18182)
	local rep
	for _, source in ipairs(list) do
		if source.kind == "rep" then
			rep = source
		end
	end
	T.ok(rep, "no reputation source")
	T.eq(rep.place.factionID, 529)
	T.eq(rep.standing, 8)
end)

T.test("real AtlasLoot: every reputation source has a standing", function()
	for itemID, list in pairs(Sources.index) do
		for _, source in ipairs(list) do
			if source.kind == "rep" then
				T.ok(type(source.standing) == "number", "item " .. itemID .. " has no standing")
			end
		end
	end
end)

T.test("real AtlasLoot: set pieces are tagged with class and tier", function()
	-- First piece of each Paladin set as AtlasLoot lists it: T0 Lightforge (188), T0.5 Soulforge (516), T1 (208).
	local function First(setID)
		for _, set in ipairs(Sources.sets) do
			if set.setID == setID then
				return set.items[1]
			end
		end
	end
	for setID, tier in pairs({ [188] = "T0", [516] = "T0.5", [208] = "T1", [217] = "T2" }) do
		local itemID = First(setID)
		T.ok(itemID, "set " .. setID .. " not found")
		local info = ns.Sets:Info(itemID)
		T.eq(info.tier, tier, "set " .. setID)
		T.eq(info.classFile, "PALADIN", "set " .. setID)
	end
	T.eq(ns.Sets:Tag(First(516)), "|cffffd100Paladin T0.5|r") -- no class colours outside the game
	-- Every known set ID is really in AtlasLoot's data (catches typos in Sets.KNOWN).
	local present = {}
	for _, set in ipairs(Sources.sets) do
		present[set.setID] = true
	end
	for setID in pairs(ns.Sets.KNOWN) do
		T.ok(present[setID], "set " .. setID .. " from Sets.KNOWN is not in AtlasLoot")
	end
end)

T.test("real AtlasLoot: a ranked route for a few Scholomance and Stratholme items", function()
	-- Scholomance: Darkmaster Gandling's Headmaster's Charge (13937); Stratholme: Baron's Cape (13340)
	local route = ns.Scoring.Rank({
		wishlist = { [13937] = true, [13340] = true, [6460] = true },
		obtained = {},
		sources = function(id) return Sources:Get(id) end,
		playerLevel = 60,
		settings = { dungeons = true, raids = true, reputation = true },
	})
	T.ok(#route.farm >= 2, "expected at least two farm places")
	for index, entry in ipairs(route.farm) do
		print(("       %d. %s: %d item(s), %.1f%% per run"):format(index, entry.place.name, entry.count,
			entry.chanceAny * 100))
	end
end)
