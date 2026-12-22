-- Set tags and tier 0 -> tier 0.5 upgrades, and how the route uses them.
local T = ...
local ns = T.ns
local Sets = ns.Sets

-- Lightforge (T0, 188) and Soulforge (T0.5, 516): a helm and a chest each. Plus an unknown set.
local SLOTS = { [10] = "head", [11] = "chest", [20] = "head", [21] = "chest", [30] = "head" }
local function Build()
	ns.db = ns.db or {}
	ns.db.phase = 9 -- show everything: the upgrade quests too
	Sets:Build({
		{ setID = 188, name = "Lightforge Armor", page = "Dungeon Set 1", items = { 10, 11 } },
		{ setID = 516, name = "Soulforge Armor", page = "Dungeon Set 2", items = { 21, 20 } },
		{ setID = 9001, name = "Forever Set", page = "Tier 7 Sets", items = { 30 } },
	}, function(itemID) return SLOTS[itemID] end)
end

T.test("sets: tier from AtlasLoot page names", function()
	T.eq(Sets.TierFromPageName("Tier 1 Sets"), "T1")
	T.eq(Sets.TierFromPageName("Tier 2.5 Sets"), "T2.5")
	T.eq(Sets.TierFromPageName("Dungeon Set 1"), "T0")
	T.eq(Sets.TierFromPageName("Dungeon Set 2"), "T0.5")
	T.eq(Sets.TierFromPageName("Zul'Gurub Sets"), nil)
end)

T.test("sets: tags show class and tier", function()
	Build()
	T.eq(Sets:Tag(20), "|cffffd100Paladin T0.5|r")
	T.eq(Sets:Tag(10), "|cffffd100Paladin T0|r")
	T.eq(Sets:Tag(30), "|cffffd100T7 set|r") -- unknown set: tier from the page name, no class
	T.eq(Sets:Tag(999), nil)
	T.eq(Sets:IsOtherClass(20, "WARRIOR"), true)
	T.eq(Sets:IsOtherClass(20, "PALADIN"), false)
	T.eq(Sets:IsOtherClass(30, "WARRIOR"), false)
end)

T.test("sets: each T0.5 piece is linked to the T0 piece of the same slot", function()
	Build()
	T.eq(Sets.upgradeOf[20], 10)
	T.eq(Sets.upgradeOf[21], 11)
	T.eq(Sets.upgradeOf[10], nil)
end)

T.test("route: a T0.5 piece is farmed through its T0 piece, or is 'ready to upgrade' if you have it", function()
	Build()
	local ubrs = { key = "d:ubrs", name = "Upper Blackrock Spire", kind = "dungeon", levelMin = 55 }
	ns.Sources.index = { [11] = { { kind = "drop", place = ubrs, boss = "General Drakkisath", rate = 7.4 } } }
	local sources = ns.Sources:GetRouteSources(21, "PALADIN")
	T.eq(#sources, 1)
	T.eq(sources[1].via, 11)
	T.eq(sources[1].boss, "General Drakkisath")
	T.eq(ns.Sources.index[11][1].via, nil) -- the original source is not changed

	local ctx = {
		wishlist = { [21] = true }, obtained = {}, playerLevel = 60, settings = {},
		sources = function(id) return ns.Sources:GetRouteSources(id, "PALADIN") end,
	}
	local route = ns.Scoring.Rank(ctx)
	T.eq(route.farm[1].place, ubrs)
	T.eq(route.farm[1].items[1].via, 11)
	T.eq(#route.upgrades, 0)

	ctx.has = function(id) return id == 11 end
	route = ns.Scoring.Rank(ctx)
	T.eq(#route.farm, 0)
	T.eq(#route.upgrades, 1)
	T.eq(route.upgrades[1].via, 11)
	T.eq(#route.unsourced, 0)
end)

T.test("route: only the set's own class can upgrade T0 into T0.5", function()
	Build()
	T.eq(#ns.Sources:GetRouteSources(21, "WARRIOR"), 0)
	T.eq(#ns.Sources:GetRouteSources(21, "PALADIN"), 1)
	-- The T0 piece itself drops for everyone.
	T.eq(#ns.Sources:GetRouteSources(11, "WARRIOR"), 1)
end)

T.test("route: Forever has no T0.5 upgrade quests yet, so T0.5 pieces have no source", function()
	Build()
	ns.db.phase = 1
	T.eq(#ns.Sources:GetRouteSources(21, "PALADIN"), 0)
	T.eq(ns.Sources:ItemAvailable(21), false)
	T.eq(ns.Sources:ItemAvailable(11), true)
	ns.db.phase = 9
	T.eq(#ns.Sources:GetRouteSources(21, "PALADIN"), 1)
	T.eq(ns.Sources:ItemAvailable(21), true)
end)
