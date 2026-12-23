local _, ns = ...

-- Counts tries: every kill of a boss that drops an item on your wishlist (one you don't have yet) is one try for it.
-- A kill is seen as a won boss encounter (by name) or as looting the boss (by npc ID). Both for one kill count once.
local Tries = {}
ns.Tries = Tries

local QUIET_SECONDS = 300 -- one kill shows up as both an encounter end and a loot window: count it once
local recent = {}         -- [itemID] = GetTime() it was last counted
local watch               -- { npcs = { [npcID] = true }, names = { [bossName] = true } }, rebuilt when things change

function Tries.Get(itemID)
	return ns.char and ns.char.tries[itemID] or 0
end

--- Sets an item's count by hand (/lr tries <item> <n>).
function Tries.Set(itemID, count)
	if not ns.char or type(itemID) ~= "number" then
		return
	end
	count = math.max(math.floor(tonumber(count) or 0), 0)
	ns.char.tries[itemID] = count > 0 and count or nil
	ns:Fire("TRIES_CHANGED")
end

--- "7 tries", or "" before the first one.
function Tries.Text(itemID)
	local count = Tries.Get(itemID)
	if count == 0 then
		return ""
	end
	return count == 1 and "1 try" or (count .. " tries")
end

--- Does this drop source come from the boss that was killed? (Trash drops aren't counted: no single kill to count.)
local function FromBoss(source, npcID, bossName)
	if source.kind ~= "drop" or source.trash then
		return false
	end
	return (npcID ~= nil and source.npcs ~= nil and source.npcs[npcID] == true)
		or (bossName ~= nil and source.boss == bossName)
end

--- Wishlist items (not obtained yet) a kill of this boss counts for.
function Tries.ItemsFor(npcID, bossName)
	local out = {}
	if not ns.char then
		return out
	end
	for itemID in pairs(ns.char.wishlist) do
		if not ns.char.obtained[itemID] then
			for _, source in ipairs(ns.Sources:GetRouteSources(itemID)) do
				if FromBoss(source, npcID, bossName) then
					table.insert(out, itemID)
					break
				end
			end
		end
	end
	table.sort(out)
	return out
end

local function Watch()
	if watch then
		return watch
	end
	watch = { npcs = {}, names = {} }
	if ns.char and ns.Sources.state == "ready" then
		for itemID in pairs(ns.char.wishlist) do
			for _, source in ipairs(ns.Sources:GetRouteSources(itemID)) do
				if source.kind == "drop" and not source.trash then
					for npcID in pairs(source.npcs or {}) do
						watch.npcs[npcID] = true
					end
					if source.boss then
						watch.names[source.boss] = true
					end
				end
			end
		end
	end
	return watch
end

local function Forget()
	watch = nil
end
ns:On("WISHLIST_CHANGED", Forget)
ns:On("SOURCES_READY", Forget)

--- A boss died: one more try for each wishlist item it drops. Returns the item IDs counted.
function Tries:Kill(npcID, bossName)
	local counted = {}
	if not ns.char or ns.Sources.state ~= "ready" then
		return counted
	end
	local now = GetTime()
	for _, itemID in ipairs(Tries.ItemsFor(npcID, bossName)) do
		if not recent[itemID] or now - recent[itemID] >= QUIET_SECONDS then
			recent[itemID] = now
			ns.char.tries[itemID] = (ns.char.tries[itemID] or 0) + 1
			table.insert(counted, itemID)
		end
	end
	if #counted > 0 then
		ns:Fire("TRIES_CHANGED") -- quietly: the lists show the new count, nothing goes to chat
	end
	return counted
end

--- Forget recent kills (tests).
function Tries:Reset()
	recent = {}
	watch = nil
end

-- The npc ID inside a creature GUID: "Creature-0-1234-289-56-1853-0000ABCD" -> 1853.
function Tries.NpcID(guid)
	if type(guid) ~= "string" then
		return nil
	end
	local unitType, _, _, _, _, id = strsplit("-", guid)
	if unitType ~= "Creature" and unitType ~= "Vehicle" then
		return nil
	end
	return tonumber(id)
end

-- No combat log here: WoW: Forever's client doesn't let addons register COMBAT_LOG_EVENT_UNFILTERED (it shows
-- "LootRoute has been blocked from an action only available to the Blizzard UI"). Kills are seen two other ways:
-- 1. Looting a boss: the loot window says which creature the loot came from.
local function OnLootOpened()
	if not GetNumLootItems or not GetLootSourceInfo then
		return
	end
	local watched, seen = Watch(), {}
	for slot = 1, GetNumLootItems() do
		local sources = { GetLootSourceInfo(slot) } -- guid, quantity, guid, quantity...
		for i = 1, #sources, 2 do
			local npcID = Tries.NpcID(sources[i])
			if npcID and watched.npcs[npcID] and not seen[npcID] then
				seen[npcID] = true
				Tries:Kill(npcID, nil)
			end
		end
	end
end
ns:RegisterEvent("LOOT_OPENED", OnLootOpened)

-- 2. Your group beats a boss encounter (also when someone else loots it).
ns:RegisterEvent("ENCOUNTER_END", function(_, _, encounterName, _, _, success)
	if success == 1 and encounterName and Watch().names[encounterName] then
		Tries:Kill(nil, encounterName)
	end
end)

-- Read AtlasLoot when you zone into a dungeon or raid, so kills there can be counted without opening the window.
ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	local _, instanceType = GetInstanceInfo()
	if (instanceType == "party" or instanceType == "raid") and C_Timer then
		C_Timer.After(3, function() ns.Sources:Build() end)
	end
end)

local function LinkOf(itemID)
	return select(2, ns.GetItemInfo(itemID)) or ("item " .. itemID)
end

--- /lr tries: list the counts; /lr tries <item> shows one; /lr tries <item> <n> sets it.
function Tries.Command(arg)
	arg = arg or ""
	local itemArg, count = arg:match("^(.-)%s+(%d+)$")
	local itemID = ns.ParseItemID(itemArg or arg)
	if itemID and count then
		Tries.Set(itemID, count)
		ns:Print(("%s: %s."):format(LinkOf(itemID), Tries.Get(itemID) > 0 and Tries.Text(itemID) or "no tries"))
		return
	elseif itemID then
		ns:Print(("%s: %s."):format(LinkOf(itemID), Tries.Get(itemID) > 0 and Tries.Text(itemID) or "no tries yet"))
		return
	end
	local list = {}
	for id, n in pairs(ns.char and ns.char.tries or {}) do
		if n > 0 and ns:IsWanted(id) then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b) return Tries.Get(a) > Tries.Get(b) end)
	if #list == 0 then
		ns:Print("no tries yet. Each kill of a boss that drops an item on your wishlist counts one.")
		return
	end
	ns:Print("tries per item (set one with /lr tries <item link> <n>):")
	for _, id in ipairs(list) do
		print(("   %s: %s%s"):format(LinkOf(id), Tries.Text(id), ns:IsObtained(id) and " (got it)" or ""))
	end
end
