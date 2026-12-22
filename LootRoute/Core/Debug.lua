local _, ns = ...

-- /lr debug: a short report of what LootRoute sees, to find out why something is missing in game.
local Debug = {}
ns.Debug = Debug

local function Count(tbl)
	local n = 0
	for _ in pairs(tbl or {}) do
		n = n + 1
	end
	return n
end

local function YesNo(value)
	return value and "|cff40ff40yes|r" or "|cffff4040no|r"
end

local function AddOnLine(name)
	local api = C_AddOns or _G
	local _, _, _, _, loadable, reason = pcall(api.GetAddOnInfo, name)
	local loaded = api.IsAddOnLoaded and api.IsAddOnLoaded(name)
	local note = ""
	if not loaded and reason then
		note = " (" .. tostring(reason) .. ")"
	elseif not loaded and not loadable then
		note = " (not loadable)"
	end
	return ("%s: loaded %s%s"):format(name, YesNo(loaded), note)
end

--- The report as a list of lines.
function Debug.Lines()
	local lines = {}
	local function Add(text, ...)
		table.insert(lines, select("#", ...) > 0 and text:format(...) or text)
	end

	local build, _, _, interface = "?", nil, nil, "?"
	if GetBuildInfo then
		build, _, _, interface = GetBuildInfo()
	end
	local className, classFile = UnitClass("player")
	Add("LootRoute %s, client %s (interface %s), %s level %d", ns.version or "?", tostring(build),
		tostring(interface), tostring(className), UnitLevel("player") or 0)
	Add("API: C_Item.GetItemInfoInstant %s, GetItemInfo %s, C_TooltipInfo %s",
		YesNo(C_Item and C_Item.GetItemInfoInstant or _G.GetItemInfoInstant),
		YesNo(C_Item and C_Item.GetItemInfo or _G.GetItemInfo), YesNo(C_TooltipInfo))

	local AL = _G.AtlasLoot
	Add("AtlasLoot: %s, ItemDB %s, Loader %s, version %s", YesNo(type(AL) == "table"),
		YesNo(type(AL) == "table" and AL.ItemDB), YesNo(type(AL) == "table" and AL.Loader),
		tostring(type(AL) == "table" and AL.CURRENT_VERSION_NUM))

	for _, name in ipairs(ns.Sources.AddOnNames()) do
		if name:find("^AtlasLoot") then
			Add("  " .. AddOnLine(name))
		end
	end

	local storage = type(AL) == "table" and AL.ItemDB and rawget(AL.ItemDB, "Storage")
	if type(storage) == "table" then
		for module, data in pairs(storage) do
			local contents = 0
			for key, content in pairs(data) do
				if type(key) == "string" and type(content) == "table" and content.items then
					contents = contents + 1
				end
			end
			Add("  data %s: %d tables", module, contents)
		end
	end

	local Sources = ns.Sources
	local kinds = {}
	for _, place in pairs(Sources.places) do
		kinds[place.kind] = (kinds[place.kind] or 0) + 1
	end
	Add("Sources: %s, %d items; dungeons %d, raids %d, factions %d; %d sets", Sources.state, Count(Sources.index),
		kinds.dungeon or 0, kinds.raid or 0, kinds.faction or 0, #Sources.sets)

	local open, closed = {}, {}
	for _, place in pairs(Sources.places) do
		if place.kind == "raid" then
			table.insert(place.available and open or closed, tostring(place.name))
		end
	end
	table.sort(open)
	table.sort(closed)
	Add("Raids open: %s", #open > 0 and table.concat(open, ", ") or "none")
	Add("Raids not out: %s", #closed > 0 and table.concat(closed, ", ") or "none")

	local bisSpecs = {}
	for spec, info in pairs(ns.Bis.lists[classFile] or {}) do
		table.insert(bisSpecs, ("%s (%s)"):format(spec, tostring(info.name)))
	end
	Add("BiS lists: %d in total; yours: %s", ns.Bis.count or 0, #bisSpecs > 0 and table.concat(bisSpecs, ", ") or "none")

	local settings = ns.char.settings
	local specs = {}
	for key, on in pairs(settings.specs) do
		if on then
			table.insert(specs, key)
		end
	end
	Add("Settings: phase %d, dungeons %s, raids %s, rep %s, levels above %d, specs %s", ns.Sources.CurrentPhase(),
		YesNo(settings.dungeons),
		YesNo(settings.raids), YesNo(settings.reputation), settings.levelAbove or 0,
		#specs > 0 and table.concat(specs, ", ") or "none")

	-- Per slot: items with a source that fit the slot, then those your class can use, then those loaded.
	local perSlot, noSlot, noInstant = {}, 0, 0
	for itemID in pairs(Sources.index) do
		local group, canUse = ns.Slots.Classify(itemID, classFile)
		if not ns.GetItemInfoInstant(itemID) then
			noInstant = noInstant + 1
		elseif not group then
			noSlot = noSlot + 1
		else
			local slot = perSlot[group.key] or { all = 0, usable = 0, loaded = 0 }
			perSlot[group.key] = slot
			slot.all = slot.all + 1
			if canUse then
				slot.usable = slot.usable + 1
				if ns.GetItemInfo(itemID) then
					slot.loaded = slot.loaded + 1
				end
			end
		end
	end
	local parts = {}
	for _, group in ipairs(ns.Slots.GROUPS) do
		local slot = perSlot[group.key]
		if slot then
			table.insert(parts, ("%s %d/%d/%d"):format(group.key, slot.all, slot.usable, slot.loaded))
		end
	end
	Add("Slots (all/usable/loaded): %s", #parts > 0 and table.concat(parts, ", ") or "none")
	Add("Not gear: %d, unknown to the client: %d", noSlot, noInstant)
	return lines
end

function Debug.Print()
	ns.Sources:Build(function()
		ns:Print("debug report:")
		for _, line in ipairs(Debug.Lines()) do
			print("   " .. line)
		end
	end)
end
