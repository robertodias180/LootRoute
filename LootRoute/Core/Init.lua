local addonName, ns = ...

ns.name = addonName
ns.title = "LootRoute"
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata or function() end)(addonName, "Version")
ns.COLOR = "|cff66ccff"
ns.ICON = "Interface\\AddOns\\LootRoute\\Media\\Icon"
ns.L = setmetatable({}, { __index = function(_, key) return key end })

-- Item API that works on old and new clients (the global versions were moved into C_Item over time).
function ns.GetItemInfo(item)
	local func = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
	if not func then
		return nil
	end
	return func(item)
end

function ns.GetItemInfoInstant(item)
	local func = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
	if not func then
		return nil
	end
	return func(item)
end

-- Per-character data. Every field must have a default here so code never has to nil-check.
local CHAR_DEFAULTS = {
	wishlist = {},  -- [itemID] = time added
	obtained = {},  -- [itemID] = time first seen in bags, bank or equipped
	runs = {},      -- [instanceID] = number of times entered
	tries = {},     -- [itemID] = kills of a boss that drops it (Tries.lua)
	settings = {
		dungeons = true,
		raids = true,
		reputation = true,
		levelAbove = 5,      -- wizard shows items up to (your level + this)
		hideObtained = true, -- wizard hides items you already have
		hideOtherClassSets = false, -- wizard hides set pieces meant for other classes
		specs = {},          -- [spec key] = true: the specs you play (wizard shows items for these)
	},
}

local GLOBAL_DEFAULTS = {
	frame = {}, -- saved window position
	phase = 1, -- content phase the realm is on: later raids, bosses and items are hidden
	dropSound = "RAID_WARNING", -- sound when a wishlist item drops (Alerts.SOUNDS)
	minimap = { show = false, angle = 200 }, -- the optional minimap button (off: the addons button has LootRoute)
}

local function ApplyDefaults(target, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(target[key]) ~= "table" then
				target[key] = {}
			end
			ApplyDefaults(target[key], value)
		elseif target[key] == nil then
			target[key] = value
		end
	end
	return target
end
ns.ApplyDefaults = ApplyDefaults

function ns:Print(...)
	print(ns.COLOR .. ns.title .. ":|r", ...)
end

---------------------------------------------------------------------------
-- Tiny callback registry so the UI can react to data changes.
---------------------------------------------------------------------------
local listeners = {}

function ns:On(event, func)
	listeners[event] = listeners[event] or {}
	table.insert(listeners[event], func)
end

function ns:Fire(event, ...)
	for _, func in ipairs(listeners[event] or {}) do
		local ok, err = pcall(func, ...)
		if not ok then
			geterrorhandler()(err)
		end
	end
end

---------------------------------------------------------------------------
-- Wishlist API
---------------------------------------------------------------------------
function ns:IsWanted(itemID)
	return ns.char ~= nil and ns.char.wishlist[itemID] ~= nil
end

function ns:SetWanted(itemID, wanted)
	if not ns.char or type(itemID) ~= "number" then
		return
	end
	if wanted then
		if ns.char.wishlist[itemID] then
			return
		end
		ns.char.wishlist[itemID] = time()
		if ns.Tracker then
			ns.Tracker:CheckItem(itemID)
		end
	else
		if not ns.char.wishlist[itemID] then
			return
		end
		ns.char.wishlist[itemID] = nil
		ns.char.obtained[itemID] = nil
	end
	ns:Fire("WISHLIST_CHANGED")
end

function ns:IsObtained(itemID)
	return ns.char ~= nil and ns.char.obtained[itemID] ~= nil
end

function ns:WishlistCount()
	local wanted, obtained = 0, 0
	if ns.char then
		for itemID in pairs(ns.char.wishlist) do
			wanted = wanted + 1
			if ns.char.obtained[itemID] then
				obtained = obtained + 1
			end
		end
	end
	return wanted, obtained
end

-- Item ID from a number, a numeric string or an item link.
function ns.ParseItemID(value)
	if type(value) == "number" then
		return value
	end
	if type(value) ~= "string" then
		return nil
	end
	local id = value:match("item:(%d+)") or value:match("^%s*(%d+)%s*$")
	return id and tonumber(id) or nil
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
ns.events = events
local handlers = {}

function ns:RegisterEvent(event, func)
	handlers[event] = handlers[event] or {}
	table.insert(handlers[event], func)
	events:RegisterEvent(event)
end

events:SetScript("OnEvent", function(_, event, ...)
	for _, func in ipairs(handlers[event] or {}) do
		local ok, err = pcall(func, event, ...)
		if not ok then
			geterrorhandler()(err)
		end
	end
end)

ns:RegisterEvent("ADDON_LOADED", function(_, loaded)
	if loaded ~= addonName then
		return
	end
	LootRouteDB = ApplyDefaults(type(LootRouteDB) == "table" and LootRouteDB or {}, GLOBAL_DEFAULTS)
	LootRouteCharDB = ApplyDefaults(type(LootRouteCharDB) == "table" and LootRouteCharDB or {}, CHAR_DEFAULTS)
	ns.db = LootRouteDB
	ns.char = LootRouteCharDB
	ns:Fire("LOADED")
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function ShowSources(arg)
	local itemID = ns.ParseItemID(arg)
	if not itemID then
		ns:Print("usage: /lr sources <item link or ID>")
		return
	end
	ns.Sources:Build(function(state)
		if state ~= "ready" then
			ns:Print(ns.Sources:StateText())
			return
		end
		local list = ns.Sources:Get(itemID)
		if #list == 0 then
			ns:Print(("item %d: no source in AtlasLoot."):format(itemID))
			return
		end
		ns:Print(("item %d:"):format(itemID))
		for _, source in ipairs(list) do
			print("   " .. ns.Sources:Describe(source))
		end
	end)
end

SLASH_LOOTROUTE1 = "/lootroute"
SLASH_LOOTROUTE2 = "/lr"
SlashCmdList.LOOTROUTE = function(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	if cmd == "" then
		ns.UI:Toggle()
	elseif cmd == "wizard" then
		ns.Wizard:Open()
	elseif cmd == "route" then
		ns.UI:Show("route")
	elseif cmd == "list" or cmd == "wishlist" then
		ns.UI:Show("wishlist")
	elseif cmd == "add" then
		local itemID = ns.ParseItemID(rest)
		if itemID then
			ns:SetWanted(itemID, true)
			ns:Print("added", rest)
		else
			ns:Print("usage: /lr add <item link or ID>")
		end
	elseif cmd == "sources" then
		ShowSources(rest)
	elseif cmd == "phase" then
		if tonumber(rest) then
			ns.Sources:SetPhase(rest)
		end
		ns:Print(("phase %d: showing %s. Change it with /lr phase <n> (9 = everything)."):format(
			ns.Sources.CurrentPhase(), ns.Sources.PhaseText()))
	elseif cmd == "tries" then
		ns.Tries.Command(rest)
	elseif cmd == "minimap" then
		ns.MinimapButton:SetEnabled(not ns.MinimapButton:IsEnabled())
		ns:Print(ns.MinimapButton:IsEnabled() and "minimap button shown." or "minimap button hidden.")
	elseif cmd == "sound" then
		ns.SoundPicker:Toggle()
	elseif cmd == "debug" then
		ns.Debug.Print()
	elseif cmd == "reload" then
		ns.Sources:Reset()
		ns.Sources:Build(function() ns:Print(ns.Sources:StateText()) end)
	else
		ns:Print("commands:")
		print("   /lr - open or close the window")
		print("   /lr wizard - choose items slot by slot")
		print("   /lr add <item link> - add an item to your wishlist")
		print("   /lr sources <item link> - print where an item comes from")
		print("   /lr reload - re-read AtlasLoot's data")
		print("   /lr phase <n> - 1 = WoW: Forever now (raids not out are hidden), 9 = everything")
		print("   /lr sound - choose the sound played when a wishlist item drops")
		print("   /lr tries [item link] [n] - list your tries per item, or set one by hand")
		print("   /lr minimap - show or hide the minimap button")
		print("   /lr debug - print what LootRoute sees (for bug reports)")
	end
end

-- Called from the addon compartment (the minimap addons button).
function LootRoute_OnAddonCompartmentClick()
	ns.UI:Toggle()
end
