-- The AtlasLoot reader against a small hand-made AtlasLoot with the same shape as the real one.
local T = ...
local ns = T.ns
local Sources = ns.Sources

local NORMAL, ALLIANCE, HORDE = 1, 2, 3

local function Content(def, typeName)
	def.GetContentType = function() return typeName end
	def.GetName = function(self) return self.name end
	return def
end

local function MakeAtlasLoot()
	local dungeons = {
		GetDifficultys = function() return { {}, {}, {} } end,
		GetDifficultyUName = function(_, dif) return ({ "normal", "alliance", "horde" })[dif] end,
		Scholomance = Content({
			name = "Scholomance", InstanceID = 289, LevelRange = { 45, 58, 60 },
			items = {
				{ name = "Darkmaster Gandling", npcID = 1853, [NORMAL] = { { 1, 13937 }, { 2, 14514 } } },
				{ name = "Trash", ExtraList = true, [NORMAL] = { { 1, 16254 } } },
				{ name = "Kirtonos", ContentPhase = 5, [NORMAL] = { { 1, 13955 } } },
				{ name = "Dungeon Set 1", TableType = "Set", [NORMAL] = { { 1, 181 } } },
			},
		}, "Dungeons"),
		MoltenCore = Content({
			name = "Molten Core", InstanceID = 409, LevelRange = { 50, 60, 60 },
			items = {
				-- Two npcs share the loot table; the best known rate wins.
				{ name = "Garr", npcID = { 12057, 99999 }, [NORMAL] = { { 1, 18564 } } },
			},
		}, "40 Raids"),
		Onyxia = Content({
			name = "Onyxia's Lair", InstanceID = 249, LevelRange = { 50, 60, 60 },
			items = { { name = "Onyxia", npcID = 10184, [NORMAL] = { { 1, 17078 } } } },
		}, "40 Raids"),
		BarrowDeeps = Content({
			name = "The Barrow Deeps", InstanceID = 9001, LevelRange = { 60, 60, 60 },
			items = { { name = "Umbrinoth", [NORMAL] = { { 1, 9002 } } } },
		}, "10 Raids"),
		WorldBosses = Content({
			name = "World Bosses", ContentPhase = 2,
			items = { { name = "Azuregos", npcID = 6109, [NORMAL] = { { 1, 19132 } } } },
		}, "40 Raids"),
		DMTomes = Content({ name = "Books", IgnoreAsSource = true, items = { { [NORMAL] = { { 1, 11733 } } } } }, "Dungeons"),
	}
	local factions = {
		GetDifficultys = dungeons.GetDifficultys,
		GetDifficultyUName = dungeons.GetDifficultyUName,
		ArgentDawn = Content({
			FactionID = 529, name = "Argent Dawn",
			items = {
				{ name = "Exalted", [NORMAL] = { { 1, "f529rep8" }, { 2, 18182 } } },
				{ name = "Revered", [NORMAL] = { { 1, "f529rep7" }, { 2, 13810 }, { 3, 18182 } } },
			},
		}, "Factions"),
		-- A faction-split table: Alliance players must only see the Alliance version.
		Warsong = Content({
			FactionID = 889, name = "Warsong",
			items = {
				{ name = "Honored", [ALLIANCE] = { { 1, "f890rep6" }, { 2, 111 } }, [HORDE] = { { 1, "f889rep6" }, { 2, 222 } } },
			},
		}, "Factions"),
	}
	local collections = {
		GetDifficultys = dungeons.GetDifficultys,
		GetDifficultyUName = dungeons.GetDifficultyUName,
		TierSets = Content({
			name = "Tier Sets", TableType = "Set",
			items = { { name = "Tier 1", [NORMAL] = { { 1, 209 }, { 2, 201 } } } },
		}, "Sets"),
	}
	local storage = {
		AtlasLootClassic_DungeonsAndRaids = dungeons,
		AtlasLootClassic_Factions = factions,
		AtlasLootClassic_Collections = collections,
	}
	local loaded = {}
	local rates = { [1853] = { [13937] = 11.5 }, [99999] = { [18564] = 15 }, [12057] = { [18564] = 12 } }
	local sets = { [209] = { 16866, 16867 }, [201] = { 16795 } }
	return {
		Locales = setmetatable({}, { __index = function(_, k) return k end }),
		Loader = {
			GetLootModuleList = function()
				return { module = {
					{ addonName = "AtlasLootClassic_DungeonsAndRaids" },
					{ addonName = "AtlasLootClassic_Factions" },
					{ addonName = "AtlasLootClassic_Collections" },
				}, custom = {} }
			end,
			LoadModule = function(_, name) loaded[name] = true end,
		},
		ItemDB = {
			Get = function(_, module) return loaded[module] and storage[module] or nil end,
			GetItemTable = function(_, module, key, boss, dif)
				local content = storage[module][key]
				local bossTable = content.items[boss]
				local typ = bossTable.TableType or content.TableType or "Item"
				return bossTable[dif], { typ }
			end,
		},
		Data = {
			Droprate = { GetData = function(_, npc, item) return rates[npc] and rates[npc][item] end },
			ItemSet = {
				GetSetItems = function(id) return sets[id] end,
				GetSetName = function(id) return "Set " .. id end,
			},
			ContentPhase = { IsActive = function(_, phase) return phase <= 1 end },
		},
	}
end

local function Build()
	ns.db = ns.db or { phase = 1 }
	Sources:Reset()
	local state
	Sources:Build(function(s) state = s end)
	T.stubs.RunTimers()
	return state
end

T.test("without AtlasLoot the state is 'missing'", function()
	_G.AtlasLoot = nil
	T.eq(Build(), "missing")
end)

T.test("reads dungeon drops with boss names and drop rates", function()
	_G.AtlasLoot = MakeAtlasLoot()
	T.eq(Build(), "ready")
	local list = Sources:Get(13937)
	T.eq(#list, 1)
	T.eq(list[1].kind, "drop")
	T.eq(list[1].place.name, "Scholomance")
	T.eq(list[1].place.kind, "dungeon")
	T.eq(list[1].place.levelMin, 45)
	T.eq(list[1].boss, "Darkmaster Gandling")
	T.eq(list[1].rate, 11.5)
	T.eq(Sources:Get(14514)[1].rate, nil)
end)

T.test("trash is flagged, set pages and IgnoreAsSource content are skipped", function()
	T.eq(Sources:Get(16254)[1].trash, true)
	T.eq(#Sources:Get(181), 0)   -- a set ID, not an item
	T.eq(#Sources:Get(11733), 0) -- IgnoreAsSource
end)

T.test("raids and world bosses are classified; raids not out on WoW: Forever are unavailable", function()
	local garr = Sources:Get(18564)[1]
	T.eq(garr.place.kind, "raid")
	T.eq(garr.rate, 15) -- best of the two npcs
	T.eq(garr.place.available, false) -- Molten Core isn't out
	local azuregos = Sources:Get(19132)[1]
	T.eq(azuregos.place.kind, "raid")
	T.eq(azuregos.place.worldBoss, true)
	T.eq(azuregos.place.available, false) -- world bosses aren't confirmed
	T.eq(Sources:Get(17078)[1].place.available, true) -- Onyxia's Lair
	T.eq(Sources:Get(9002)[1].place.available, true) -- The Barrow Deeps
end)

T.test("phase 1 opens every dungeon boss; phase 9 shows everything", function()
	local kirtonos = Sources:Get(13955)[1]
	T.eq(kirtonos.place.name, "Scholomance")
	T.eq(kirtonos.place.available, true) -- AtlasLoot's Classic phase 5 doesn't apply
	T.eq(Sources:ItemAvailable(13955), true)
	Sources:SetPhase(9)
	T.eq(Sources:Get(18564)[1].place.available, true)
	T.eq(Sources:Get(19132)[1].place.available, true)
	Sources:SetPhase(1)
	T.eq(Sources:Get(18564)[1].place.available, false)
	T.eq(Sources.PhaseText(1):find("Barrow", 1, true) ~= nil or Sources.PhaseText(1):find("raids", 1, true) ~= nil, true)
end)

T.test("reputation items get the lowest standing that sells them", function()
	local mantle = Sources:Get(18182)
	T.eq(#mantle, 2) -- listed under Exalted and Revered (two rows of the same faction)
	local sunfruit = Sources:Get(13810)[1]
	T.eq(sunfruit.kind, "rep")
	T.eq(sunfruit.standing, 7)
	T.eq(sunfruit.place.factionID, 529)
end)

T.test("faction-split tables only use the player's faction", function()
	T.eq(#Sources:Get(111), 1)
	T.eq(#Sources:Get(222), 0)
end)

T.test("collects tier sets from Collections for 'Add a set'", function()
	T.eq(#Sources.sets, 2)
	T.eq(Sources.sets[1].items[1], 16795) -- sorted by name: "Set 201" before "Set 209"
end)

T.test("finds and loads modules from the addon list when AtlasLoot's loader knows none", function()
	local AL = MakeAtlasLoot()
	local storage = {}
	local realGet = AL.ItemDB.Get
	-- Forever-like: the loader lists nothing and its LoadModule does nothing.
	AL.Loader = { GetLootModuleList = function() return { module = {}, custom = {} } end, LoadModule = function() end }
	local loaded = {}
	AL.ItemDB.Get = function(self, module)
		return loaded[module] and storage[module] or nil
	end
	-- Fill storage through the real fake once, by loading everything there.
	local full = MakeAtlasLoot()
	for _, name in ipairs({ "AtlasLootClassic_DungeonsAndRaids", "AtlasLootClassic_Factions" }) do
		full.Loader.LoadModule(nil, name)
		storage[name] = full.ItemDB.Get(nil, name)
	end
	AL.ItemDB.GetItemTable = full.ItemDB.GetItemTable
	local addons = { "AtlasLootClassic", "AtlasLootClassic_DungeonsAndRaids", "AtlasLootClassic_Factions",
		"AtlasLootClassic_Options", "SomethingElse" }
	_G.C_AddOns = {
		GetNumAddOns = function() return #addons end,
		GetAddOnInfo = function(i) return addons[i] end,
		IsAddOnLoaded = function(name) return loaded[name] == true end,
		LoadAddOn = function(name) loaded[name] = true end,
	}
	_G.AtlasLoot = AL
	T.eq(Build(), "ready")
	T.eq(loaded.AtlasLootClassic_DungeonsAndRaids, true)
	T.eq(loaded.AtlasLootClassic_Options, nil)
	T.eq(Sources:Get(13937)[1].place.name, "Scholomance")
	T.eq(Sources:Get(13810)[1].kind, "rep")
	_G.C_AddOns = nil
	AL.ItemDB.Get = realGet
end)

T.test("IsLootAddOn skips AtlasLoot's core and helper addons", function()
	T.eq(Sources.IsLootAddOn("AtlasLootClassic"), false)
	T.eq(Sources.IsLootAddOn("AtlasLootClassic_BiS_ToolTip"), false)
	T.eq(Sources.IsLootAddOn("AtlasLootClassic_Options"), false)
	T.eq(Sources.IsLootAddOn("AtlasLootClassic_DungeonsAndRaids"), true)
	T.eq(Sources.IsLootAddOn("AtlasLootClassic_BiS"), true)
	T.eq(Sources.IsLootAddOn("Questie"), false)
end)
