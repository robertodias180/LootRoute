local _, ns = ...

-- Pure ranking logic (no WoW API calls) so it can be tested outside the game.
local Scoring = {}
ns.Scoring = Scoring

-- Guesses used when AtlasLoot has no drop rate for an item. Shown with a "?" in the UI.
Scoring.UNKNOWN_BOSS_RATE = 10   -- percent
Scoring.UNKNOWN_TRASH_RATE = 1   -- percent

local function Chance(source)
	if source.rate then
		return math.min(math.max(source.rate / 100, 0), 1), true
	end
	return (source.trash and Scoring.UNKNOWN_TRASH_RATE or Scoring.UNKNOWN_BOSS_RATE) / 100, false
end

local function ByName(a, b)
	return (a.place.name or "") < (b.place.name or "")
end

local function ByValue(a, b)
	if math.abs(a.expected - b.expected) > 1e-9 then
		return a.expected > b.expected
	end
	if a.count ~= b.count then
		return a.count > b.count
	end
	return ByName(a, b)
end

-- Reputation: places where you can already buy something come first, then the fewest standings to go.
local function ByReputation(a, b)
	if (a.ready > 0) ~= (b.ready > 0) then
		return a.ready > 0
	end
	if a.toGo ~= b.toGo then
		return a.toGo < b.toGo
	end
	if a.count ~= b.count then
		return a.count > b.count
	end
	return ByName(a, b)
end

--- Adds one source of a wanted item to a place's entry.
function Scoring.AddSource(entry, itemID, source)
	local item = entry.itemsByID[itemID]
	if not item then
		item = { itemID = itemID, miss = 1, known = true, bosses = {}, via = source.via }
		entry.itemsByID[itemID] = item
		table.insert(entry.items, item)
	end
	if source.kind == "rep" then
		item.standing = item.standing and math.min(item.standing, source.standing or 8) or (source.standing or 8)
	else
		local chance, known = Chance(source)
		item.miss = item.miss * (1 - chance)
		item.known = item.known and known
		table.insert(item.bosses, { boss = source.boss, rate = source.rate, trash = source.trash })
	end
end

--[[
ctx = {
	wishlist = { [itemID] = true-ish },
	obtained = { [itemID] = true-ish },
	sources = function(itemID) -> { source, ... },
	playerLevel = number,
	settings = { dungeons = bool, raids = bool, reputation = bool },
	standing = function(factionID) -> standing (1-8) or nil,
	saved = function(place) -> true if locked out this week,
	runs = function(place) -> number of runs so far,
	has = function(itemID) -> true if you own the item (for "ready to upgrade"),
}
]]
function Scoring.Rank(ctx)
	local result = {
		farm = {}, weekly = {}, reputation = {}, later = {}, unsourced = {}, upgrades = {}, obtained = 0, wanted = 0,
	}
	local settings = ctx.settings or {}
	local byPlace = {}

	local function EntryFor(place)
		local entry = byPlace[place]
		if not entry then
			entry = { place = place, items = {}, itemsByID = {} }
			byPlace[place] = entry
		end
		return entry
	end

	local wantedIDs = {}
	for itemID in pairs(ctx.wishlist) do
		table.insert(wantedIDs, itemID)
	end
	table.sort(wantedIDs)

	for _, itemID in ipairs(wantedIDs) do
		result.wanted = result.wanted + 1
		if ctx.obtained[itemID] then
			result.obtained = result.obtained + 1
		else
			local list = ctx.sources(itemID)
			if #list == 0 then
				table.insert(result.unsourced, itemID)
			end
			local readyToUpgrade = nil
			for _, source in ipairs(list) do
				if source.via and ctx.has and ctx.has(source.via) then
					-- You own the base piece already: no farming needed, just the upgrade quest.
					readyToUpgrade = source.via
				else
					Scoring.AddSource(EntryFor(source.place), itemID, source)
				end
			end
			if readyToUpgrade then
				table.insert(result.upgrades, { itemID = itemID, via = readyToUpgrade })
			end
		end
	end

	for place, entry in pairs(byPlace) do
		entry.itemsByID = nil
		entry.count = #entry.items
		entry.runs = ctx.runs and ctx.runs(place) or 0

		if place.kind == "faction" then
			if settings.reputation ~= false then
				local current = ctx.standing and ctx.standing(place.factionID) or nil
				local ready, need = 0, 0
				for _, item in ipairs(entry.items) do
					if current and current >= item.standing then
						ready = ready + 1
					end
					need = math.max(need, item.standing)
				end
				entry.current = current
				entry.need = need
				entry.ready = ready
				entry.toGo = math.max(need - (current or 4), 0)
				table.sort(entry.items, function(a, b)
					if a.standing ~= b.standing then
						return a.standing < b.standing
					end
					return a.itemID < b.itemID
				end)
				table.insert(result.reputation, entry)
			end
		else
			local expected, miss = 0, 1
			for _, item in ipairs(entry.items) do
				item.chance = 1 - item.miss
				item.miss = nil
				expected = expected + item.chance
				miss = miss * (1 - item.chance)
			end
			table.sort(entry.items, function(a, b)
				if a.chance ~= b.chance then
					return a.chance > b.chance
				end
				return a.itemID < b.itemID
			end)
			entry.expected = expected
			entry.chanceAny = 1 - miss

			local enabled = (place.kind == "raid" and settings.raids ~= false)
				or (place.kind ~= "raid" and settings.dungeons ~= false)
			if enabled then
				if place.available == false then
					entry.reason = "unavailable"
					table.insert(result.later, entry)
				elseif place.levelMin and ctx.playerLevel and ctx.playerLevel < place.levelMin then
					entry.reason = "level"
					table.insert(result.later, entry)
				elseif place.kind == "raid" then
					entry.saved = (not place.worldBoss) and ctx.saved and ctx.saved(place) or false
					table.insert(result.weekly, entry)
				else
					table.insert(result.farm, entry)
				end
			end
		end
	end

	table.sort(result.farm, ByValue)
	table.sort(result.weekly, function(a, b)
		if a.saved ~= b.saved then
			return not a.saved
		end
		return ByValue(a, b)
	end)
	table.sort(result.reputation, ByReputation)
	table.sort(result.later, function(a, b)
		local la, lb = a.place.levelMin or 0, b.place.levelMin or 0
		if la ~= lb then
			return la < lb
		end
		return ByValue(a, b)
	end)
	return result
end

--- Chance of getting at least one of the entry's items in n runs.
function Scoring.ChanceInRuns(chanceAny, runs)
	return 1 - (1 - chanceAny) ^ runs
end

--- Runs needed for a 50% chance of at least one wanted item (nil if the chance is 0).
function Scoring.RunsForHalf(chanceAny)
	if chanceAny <= 0 then
		return nil
	end
	if chanceAny >= 1 then
		return 1
	end
	return math.ceil(math.log(0.5) / math.log(1 - chanceAny))
end
