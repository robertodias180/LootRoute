-- Just enough of the WoW API to load LootRoute's core files and AtlasLoot's data files outside the game.
local stubs = {}

local timers = {}
function stubs.RunTimers()
	while #timers > 0 do
		local list = timers
		timers = {}
		for _, func in ipairs(list) do
			func()
		end
	end
end

local function Noop() end
local frameMeta = { __index = function() return Noop end }

function stubs.Install(opts)
	opts = opts or {}
	_G.CreateFrame = function() return setmetatable({}, frameMeta) end
	_G.C_Timer = { After = function(_, func) table.insert(timers, func) end }
	_G.InCombatLockdown = function() return false end
	_G.UnitFactionGroup = function() return opts.faction or "Alliance" end
	_G.UnitLevel = function() return opts.level or 60 end
	_G.UnitClass = function() return "Warrior", opts.class or "WARRIOR" end
	_G.time = os.time
	_G.GetTime = os.clock
	_G.geterrorhandler = function() return function(err) error(err, 0) end end
	_G.SlashCmdList = {}
	_G.UISpecialFrames = {}
	_G.hooksecurefunc = Noop
	_G.FACTION_ALLIANCE, _G.FACTION_HORDE = "Alliance", "Horde"
	_G.UNKNOWN = "Unknown"
	_G.C_Item = {
		-- itemInfo[id] = { equipLoc, classID, subclassID }
		GetItemInfoInstant = function(itemID)
			local info = opts.itemInfo and opts.itemInfo[itemID]
			if not info then
				return nil
			end
			return itemID, "", "", info[1], 0, info[2], info[3]
		end,
	}
	_G.GetItemInfo = function() return nil end
	-- WoW's string.split(delimiter, text)
	string.split = function(delimiter, text) -- luacheck: ignore 122
		local out, start = {}, 1
		while true do
			local i, j = text:find(delimiter, start, true)
			if not i then
				table.insert(out, text:sub(start))
				break
			end
			table.insert(out, text:sub(start, i - 1))
			start = j + 1
		end
		return unpack(out)
	end
	_G.strsplit = string.split
end

--- Loads LootRoute's core files into a fresh namespace and returns it.
function stubs.LoadCore(root)
	local ns = {}
	for _, file in ipairs({ "Core/Init.lua", "Core/Slots.lua", "Core/Scoring.lua", "Core/Sources.lua", "Core/Sets.lua",
		"Core/Specs.lua", "Core/Bis.lua" }) do
		local chunk = assert(loadfile(root .. "/LootRoute/" .. file))
		chunk("LootRoute", ns)
	end
	return ns
end

return stubs
