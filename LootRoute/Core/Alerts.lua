local _, ns = ...

-- Plays a sound (one of the game's own) and shows a message when an item on your wishlist drops:
-- in your loot window, as a group loot roll, or when it lands in your bags some other way (quest, mail...).
local Alerts = {}
ns.Alerts = Alerts

-- The game's own sounds to choose from. key: SOUNDKIT name, id: its sound kit ID if the name is missing.
Alerts.SOUNDS = {
	{ key = "NONE", label = "No sound" },
	{ key = "RAID_WARNING", id = 8959, label = "Raid warning" },
	{ key = "READY_CHECK", id = 8960, label = "Ready check" },
	{ key = "LEVELUPSOUND", id = 888, label = "Level up" },
	{ key = "ALARM_CLOCK_WARNING_3", id = 12889, label = "Alarm clock" },
	{ key = "PVP_THROUGH_QUEUE", id = 8458, label = "Battleground ready" },
	{ key = "IG_QUEST_LIST_COMPLETE", id = 878, label = "Quest complete" },
	{ key = "LOOT_WINDOW_COIN_SOUND", id = 120, label = "Coins" },
	{ key = "AUCTION_WINDOW_OPEN", id = 5274, label = "Auction house" },
	{ key = "IG_PLAYER_INVITE", id = 880, label = "Group invite" },
	{ key = "TELL_MESSAGE", id = 3081, label = "Whisper" },
	{ key = "MAP_PING", id = 3175, label = "Map ping" },
	{ key = "IG_MAINMENU_OPTION_CHECKBOX_ON", id = 856, label = "Click" },
}
Alerts.DEFAULT = "RAID_WARNING"

local byKey = {}
for _, sound in ipairs(Alerts.SOUNDS) do
	byKey[sound.key] = sound
end

function Alerts.Get(key)
	return byKey[key] or byKey[Alerts.DEFAULT]
end

--- The chosen sound (from the saved settings).
function Alerts.Current()
	return Alerts.Get(ns.db and ns.db.dropSound or Alerts.DEFAULT)
end

function Alerts.SetCurrent(key)
	if ns.db and byKey[key] then
		ns.db.dropSound = key
	end
end

--- Plays a sound from the list. Uses the Master channel so it plays even with sound effects turned off.
function Alerts.Play(sound)
	sound = sound or Alerts.Current()
	if sound.key == "NONE" then
		return false
	end
	local id = (SOUNDKIT and SOUNDKIT[sound.key]) or sound.id
	if not id or not PlaySound then
		return false
	end
	local ok, played = pcall(PlaySound, id, "Master")
	return ok and played ~= false
end

-- One alert per item: a drop seen in the loot window, then a roll, then the bag update only alert once.
local QUIET_SECONDS = 120
local alerted = {}

--- Alerts for an item if it is on your wishlist and you don't have it yet. Returns true if it alerted.
function Alerts:Check(itemOrLink, how)
	local itemID = ns.ParseItemID(itemOrLink)
	if not itemID or not ns.char or not ns:IsWanted(itemID) or ns:IsObtained(itemID) then
		return false
	end
	local now = GetTime()
	if alerted[itemID] and now - alerted[itemID] < QUIET_SECONDS then
		return false
	end
	alerted[itemID] = now
	Alerts.Play()
	local link = (type(itemOrLink) == "string" and itemOrLink:find("|H")) and itemOrLink
		or select(2, ns.GetItemInfo(itemID)) or ("item " .. itemID)
	local text = ("%s %s!"):format(link, how or "dropped")
	ns:Print("wishlist item " .. text)
	if UIErrorsFrame and UIErrorsFrame.AddMessage then
		UIErrorsFrame:AddMessage("LootRoute: " .. text, 0.4, 0.8, 1)
	end
	return true
end

--- Forget earlier alerts (tests).
function Alerts:Reset()
	alerted = {}
end

-- Your loot window (a corpse, a chest, fishing...).
local function CheckLootWindow()
	if not GetNumLootItems or not GetLootSlotLink then
		return
	end
	for slot = 1, GetNumLootItems() do
		local link = GetLootSlotLink(slot)
		if link then
			Alerts:Check(link, "dropped")
		end
	end
end
ns:RegisterEvent("LOOT_READY", CheckLootWindow)
ns:RegisterEvent("LOOT_OPENED", CheckLootWindow)

-- Group loot: need/greed rolls.
ns:RegisterEvent("START_LOOT_ROLL", function(_, rollID)
	if GetLootRollItemLink and rollID then
		Alerts:Check(GetLootRollItemLink(rollID), "dropped (roll for it!)")
	end
end)
