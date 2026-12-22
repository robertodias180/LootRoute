-- Ranking rules: more wanted items and better drop rates rank higher, filters and lockouts are respected.
local T = ...
local ns = T.ns
local Rank = ns.Scoring.Rank

local strat = { key = "d:strat", name = "Stratholme", kind = "dungeon", levelMin = 45, instanceID = 329 }
local scholo = { key = "d:scholo", name = "Scholomance", kind = "dungeon", levelMin = 45, instanceID = 289 }
local deadmines = { key = "d:dm", name = "The Deadmines", kind = "dungeon", levelMin = 10, instanceID = 36 }
local mc = { key = "d:mc", name = "Molten Core", kind = "raid", levelMin = 50, instanceID = 409 }
local azuregos = { key = "d:wb", name = "World Bosses", kind = "raid", worldBoss = true }
local future = { key = "d:new", name = "New Place", kind = "dungeon", levelMin = 1, available = false }
local dawn = { key = "f:ad", name = "Argent Dawn", kind = "faction", factionID = 529 }

local function Drop(place, rate, boss)
	return { kind = "drop", place = place, rate = rate, boss = boss or "Boss" }
end

local function Context(wishlist, sources, extra)
	local ctx = {
		wishlist = {},
		obtained = {},
		sources = function(itemID) return sources[itemID] or {} end,
		playerLevel = 60,
		settings = { dungeons = true, raids = true, reputation = true },
	}
	for _, itemID in ipairs(wishlist) do
		ctx.wishlist[itemID] = true
	end
	for key, value in pairs(extra or {}) do
		ctx[key] = value
	end
	return ctx
end

T.test("a dungeon with three wanted items beats one with a single item at the same rate", function()
	local sources = {
		[1] = { Drop(scholo, 10) }, [2] = { Drop(scholo, 10) }, [3] = { Drop(scholo, 10) },
		[4] = { Drop(strat, 10) },
	}
	local route = Rank(Context({ 1, 2, 3, 4 }, sources))
	T.eq(#route.farm, 2)
	T.eq(route.farm[1].place, scholo)
	T.eq(route.farm[1].count, 3)
	T.near(route.farm[1].expected, 0.3)
	T.near(route.farm[1].chanceAny, 1 - 0.9 ^ 3)
end)

T.test("drop rates matter: one 60% item beats two 5% items", function()
	local sources = { [1] = { Drop(strat, 60) }, [2] = { Drop(scholo, 5) }, [3] = { Drop(scholo, 5) } }
	local route = Rank(Context({ 1, 2, 3 }, sources))
	T.eq(route.farm[1].place, strat)
end)

T.test("an item from two bosses in the same place combines both chances", function()
	local sources = { [1] = { Drop(strat, 50, "A"), Drop(strat, 50, "B") } }
	local route = Rank(Context({ 1 }, sources))
	T.near(route.farm[1].items[1].chance, 0.75)
	T.eq(#route.farm[1].items[1].bosses, 2)
end)

T.test("an item in two places counts in both", function()
	local sources = { [1] = { Drop(strat, 10), Drop(scholo, 10) } }
	local route = Rank(Context({ 1 }, sources))
	T.eq(#route.farm, 2)
end)

T.test("unknown drop rates use the guess (boss 10%, trash 1%) and are flagged", function()
	local sources = { [1] = { Drop(strat, nil) }, [2] = { { kind = "drop", place = scholo, boss = "Trash", trash = true } } }
	local route = Rank(Context({ 1, 2 }, sources))
	T.eq(route.farm[1].place, strat)
	T.near(route.farm[1].expected, 0.10)
	T.eq(route.farm[1].items[1].known, false)
	T.near(route.farm[2].expected, 0.01)
end)

T.test("obtained items drop out of the route", function()
	local sources = { [1] = { Drop(strat, 10) }, [2] = { Drop(strat, 10) } }
	local ctx = Context({ 1, 2 }, sources)
	ctx.obtained[1] = true
	local route = Rank(ctx)
	T.eq(route.farm[1].count, 1)
	T.eq(route.obtained, 1)
	T.eq(route.wanted, 2)
end)

T.test("raids go to the weekly list, saved raids sink to the bottom, world bosses are never 'saved'", function()
	local onyxia = { key = "d:ony", name = "Onyxia's Lair", kind = "raid", levelMin = 50 }
	local sources = { [1] = { Drop(mc, 20) }, [2] = { Drop(onyxia, 10) }, [3] = { Drop(azuregos, 10) } }
	local route = Rank(Context({ 1, 2, 3 }, sources, { saved = function(place) return place == mc or place == azuregos end }))
	T.eq(#route.farm, 0)
	T.eq(#route.weekly, 3)
	T.eq(route.weekly[3].place, mc)
	T.eq(route.weekly[3].saved, true)
	for _, entry in ipairs(route.weekly) do
		if entry.place == azuregos then
			T.eq(entry.saved, false)
		end
	end
end)

T.test("places above your level and unreleased places go to 'not yet'", function()
	local sources = { [1] = { Drop(strat, 10) }, [2] = { Drop(deadmines, 10) }, [3] = { Drop(future, 10) } }
	local route = Rank(Context({ 1, 2, 3 }, sources, { playerLevel = 20 }))
	T.eq(#route.farm, 1)
	T.eq(route.farm[1].place, deadmines)
	T.eq(#route.later, 2)
	local reasons = {}
	for _, entry in ipairs(route.later) do
		reasons[entry.place.name] = entry.reason
	end
	T.eq(reasons["Stratholme"], "level")
	T.eq(reasons["New Place"], "unavailable")
end)

T.test("turning off dungeons, raids or reputation hides them", function()
	local sources = {
		[1] = { Drop(strat, 10) }, [2] = { Drop(mc, 10) },
		[3] = { { kind = "rep", place = dawn, standing = 6 } },
	}
	local ctx = Context({ 1, 2, 3 }, sources)
	ctx.settings = { dungeons = false, raids = false, reputation = false }
	local route = Rank(ctx)
	T.eq(#route.farm + #route.weekly + #route.reputation, 0)
end)

T.test("reputation: shows what is ready to buy and how many standings to go", function()
	local timbermaw = { key = "f:tm", name = "Timbermaw Hold", kind = "faction", factionID = 576 }
	local sources = {
		[1] = { { kind = "rep", place = dawn, standing = 6 } },  -- Honored
		[2] = { { kind = "rep", place = dawn, standing = 8 } },  -- Exalted
		[3] = { { kind = "rep", place = timbermaw, standing = 7 } },
	}
	local standings = { [529] = 6, [576] = 4 }
	local route = Rank(Context({ 1, 2, 3 }, sources, { standing = function(id) return standings[id] end }))
	T.eq(#route.reputation, 2)
	local first = route.reputation[1]
	T.eq(first.place, dawn) -- something is ready to buy there
	T.eq(first.ready, 1)
	T.eq(first.need, 8)
	T.eq(first.toGo, 2)
	T.eq(route.reputation[2].toGo, 3)
end)

T.test("items with no source are listed so the player knows", function()
	local route = Rank(Context({ 99 }, {}))
	T.eq(#route.unsourced, 1)
	T.eq(route.unsourced[1], 99)
end)

T.test("RunsForHalf", function()
	T.eq(ns.Scoring.RunsForHalf(0.5), 1)
	T.eq(ns.Scoring.RunsForHalf(0.1), 7)
	T.eq(ns.Scoring.RunsForHalf(0), nil)
end)
