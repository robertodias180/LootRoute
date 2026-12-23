local _, ns = ...

-- Ticks wishlist items off when they show up in your bags, bank or equipment, and counts instance runs.
local Tracker = {}
ns.Tracker = Tracker

local function Has(itemID)
	local count = 0
	if C_Item and C_Item.GetItemCount then
		count = C_Item.GetItemCount(itemID, true) or 0 -- true: include the bank
	elseif GetItemCount then
		count = GetItemCount(itemID, true) or 0
	end
	if count > 0 then
		return true
	end
	local isEquipped = C_Item and C_Item.IsEquippedItem or IsEquippedItem
	return isEquipped ~= nil and isEquipped(itemID) == true
end

Tracker.Has = Has

--- Marks the item obtained if you have it. Returns true when it was newly obtained.
function Tracker:CheckItem(itemID)
	if not ns.char or not ns.char.wishlist[itemID] or ns.char.obtained[itemID] then
		return false
	end
	if Has(itemID) then
		ns.char.obtained[itemID] = time()
		return true
	end
	return false
end

-- " after 7 tries" once you've counted some.
function Tracker.AfterTries(itemID)
	local tries = ns.Tries and ns.Tries.Text(itemID) or ""
	return tries ~= "" and (" after " .. tries) or ""
end

function Tracker:CheckAll()
	if not ns.char then
		return
	end
	local newly = {}
	for itemID in pairs(ns.char.wishlist) do
		-- Alert first (it skips items already obtained), unless the drop alerted a moment ago.
		local alerted = not ns.char.obtained[itemID] and Has(itemID) and ns.Alerts
			and ns.Alerts:Check(itemID, "is yours" .. Tracker.AfterTries(itemID) .. ". Ticked off your wishlist")
		if self:CheckItem(itemID) then
			table.insert(newly, { itemID = itemID, alerted = alerted })
		end
	end
	if #newly > 0 then
		for _, got in ipairs(newly) do
			if not got.alerted then
				local link = select(2, ns.GetItemInfo(got.itemID)) or ("item " .. got.itemID)
				ns:Print("got " .. link .. Tracker.AfterTries(got.itemID) .. "! Ticked off your wishlist.")
			end
		end
		ns:Fire("WISHLIST_CHANGED")
	end
end

-- Bag updates come in bursts; check once they settle.
local pending = false
local function QueueCheck()
	if pending then
		return
	end
	pending = true
	C_Timer.After(0.5, function()
		pending = false
		Tracker:CheckAll()
	end)
end

ns:RegisterEvent("BAG_UPDATE_DELAYED", QueueCheck)
ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", QueueCheck)
ns:RegisterEvent("BANKFRAME_OPENED", QueueCheck)

---------------------------------------------------------------------------
-- Runs: one run each time you zone into a dungeon or raid from outside.
---------------------------------------------------------------------------
local lastInstanceID = nil

ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	QueueCheck()
	if RequestRaidInfo then
		RequestRaidInfo() -- refreshes raid lockouts
	end
	if not ns.char then
		return
	end
	local _, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
	local inside = (instanceType == "party" or instanceType == "raid") and instanceID or nil
	if inside and inside ~= lastInstanceID then
		ns.char.runs[inside] = (ns.char.runs[inside] or 0) + 1
		ns:Fire("RUNS_CHANGED")
	end
	lastInstanceID = inside
end)

function Tracker:Runs(place)
	return place.instanceID and ns.char and ns.char.runs[place.instanceID] or 0
end

---------------------------------------------------------------------------
-- Raid lockouts
---------------------------------------------------------------------------
local savedNames = {}

local function RefreshLockouts()
	savedNames = {}
	if not GetNumSavedInstances then
		return
	end
	for i = 1, GetNumSavedInstances() do
		local name, _, reset, _, locked = GetSavedInstanceInfo(i)
		if name and locked and (reset or 0) > 0 then
			savedNames[name] = true
		end
	end
	ns:Fire("LOCKOUTS_CHANGED")
end
ns:RegisterEvent("UPDATE_INSTANCE_INFO", RefreshLockouts)

function Tracker:IsSaved(place)
	if place.instanceID and GetRealZoneText then
		local zone = GetRealZoneText(place.instanceID)
		if zone and zone ~= "" and savedNames[zone] then
			return true
		end
	end
	return savedNames[place.name] == true
end

---------------------------------------------------------------------------
-- Reputation standing (1 Hated ... 8 Exalted)
---------------------------------------------------------------------------
function Tracker:Standing(factionID)
	if not factionID then
		return nil
	end
	if C_Reputation and C_Reputation.GetFactionDataByID then
		local data = C_Reputation.GetFactionDataByID(factionID)
		if data and data.reaction then
			return data.reaction
		end
	end
	if GetFactionInfoByID then
		local _, _, standing = GetFactionInfoByID(factionID)
		return standing
	end
	return nil
end

---------------------------------------------------------------------------
-- The ranking for the current character
---------------------------------------------------------------------------
function ns:BuildRoute()
	return ns.Scoring.Rank({
		wishlist = ns.char.wishlist,
		obtained = ns.char.obtained,
		sources = function(itemID) return ns.Sources:GetRouteSources(itemID) end,
		has = Has,
		playerLevel = UnitLevel("player"),
		settings = ns.char.settings,
		standing = function(factionID) return Tracker:Standing(factionID) end,
		saved = function(place) return Tracker:IsSaved(place) end,
		runs = function(place) return Tracker:Runs(place) end,
	})
end
