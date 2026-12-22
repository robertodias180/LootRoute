local _, ns = ...

-- Best-in-slot lists from AtlasLoot Forever's BestInSlot module (AtlasLootClassic_BiS).
-- It has one table per spec, named like "Paladin Holy BiS (Phase 0)", with one page per slot whose items are listed
-- best first. We keep each item's rank (1 = BiS) per class and spec, for the latest phase of each list.
local Bis = {}
ns.Bis = Bis

Bis.ranks = {}  -- [classFile][specKey][itemID] = rank (1 = best)
Bis.lists = {}  -- [classFile][specKey] = { name, phase }
Bis.count = 0

-- Words in a list's name (or its key) -> our spec keys (Specs.BY_CLASS). Matched by the start of each word.
local SPEC_WORDS = {
	WARRIOR = { arms = "arms", fury = "fury", prot = "prot", tank = "prot", def = "prot" },
	PALADIN = { holy = "holy", prot = "prot", tank = "prot", ret = "ret" },
	HUNTER = { beast = "bm", bm = "bm", marks = "mm", mm = "mm", surv = "surv", sv = "surv" },
	ROGUE = { assa = "assa", combat = "combat", sub = "sub" },
	PRIEST = { disc = "disc", holy = "holy", shadow = "shadow" },
	SHAMAN = { ele = "ele", enh = "enh", resto = "resto" },
	MAGE = { arcane = "arcane", fire = "fire", frost = "frost" },
	WARLOCK = { aff = "affli", demo = "demo", destro = "destro" },
	DRUID = { balance = "balance", boomkin = "balance", moonkin = "balance", bear = "bear", tank = "bear",
		guardian = "bear", feral = "cat", cat = "cat", resto = "resto" },
}

-- Class from a name's first word or a key's start ("Warlock" before "Warrior"; "Pal" is a paladin).
local CLASS_WORDS = {
	{ "warlock", "WARLOCK" }, { "warrior", "WARRIOR" }, { "paladin", "PALADIN" }, { "pal", "PALADIN" },
	{ "priest", "PRIEST" }, { "rogue", "ROGUE" }, { "hunter", "HUNTER" }, { "shaman", "SHAMAN" },
	{ "mage", "MAGE" }, { "druid", "DRUID" },
}

local function ClassOf(text)
	text = text:lower()
	for _, entry in ipairs(CLASS_WORDS) do
		if text:sub(1, #entry[1]) == entry[1] then
			return entry[2], text:sub(#entry[1] + 1)
		end
	end
	return nil
end

local function SpecOfWords(classFile, text)
	local words = SPEC_WORDS[classFile] or {}
	for word in text:lower():gmatch("%a+") do
		for prefix, spec in pairs(words) do
			if word:sub(1, #prefix) == prefix then
				return spec
			end
		end
	end
	-- Keys are one word ("DruidBear"): look inside it too.
	local flat = text:lower():gsub("[^%a]", "")
	for prefix, spec in pairs(words) do
		if flat:find(prefix, 1, true) == 1 then
			return spec
		end
	end
	return nil
end

--- The class, spec key and phase of a list, from its name ("Rogue Combat BiS (Phase 0)") or its key ("DruidBear").
--- A list that names only its class ("Rogue BiS") gets spec "*": it counts for every spec of that class.
function Bis.ParseList(name, key)
	local classFile, spec
	name = type(name) == "string" and name or ""
	local first, rest = name:match("^(%a+)%s*(.-)%s*[Bb][Ii][Ss]")
	if first then
		classFile = ClassOf(first)
		if classFile then
			spec = SpecOfWords(classFile, rest)
		end
	end
	if not classFile and type(key) == "string" then
		local keyRest
		classFile, keyRest = ClassOf(key)
		if classFile then
			spec = SpecOfWords(classFile, keyRest)
		end
	elseif classFile and not spec and type(key) == "string" then
		local _, keyRest = ClassOf(key)
		spec = keyRest and SpecOfWords(classFile, keyRest)
	end
	if not classFile then
		return nil
	end
	local phase = tonumber(name:match("[Pp]hase%s*(%d+)")) or 0
	return classFile, spec or "*", phase
end

local function IsBisModule(module)
	return module:find("BiS", 1, true) ~= nil or module:find("BestInSlot", 1, true) ~= nil
end

--- Reads every BiS list in AtlasLoot's item database (its modules must be loaded already).
function Bis:Build(AL)
	self.ranks, self.lists = {}, {}
	local itemDB = type(AL) == "table" and AL.ItemDB
	local storage = itemDB and rawget(itemDB, "Storage")
	if type(storage) ~= "table" then
		return 0
	end
	local count = 0
	for module, data in pairs(storage) do
		if type(module) == "string" and IsBisModule(module) and type(data) == "table" then
			for key, content in pairs(data) do
				if type(key) == "string" and type(content) == "table" and type(content.items) == "table" then
					local okName, name = pcall(content.GetName, content, true)
					local classFile, spec, phase = Bis.ParseList(okName and name or content.name, key)
					local byClass = classFile and (self.lists[classFile] or {})
					local had = byClass and byClass[spec]
					if classFile and (not had or phase > had.phase) then
						self.lists[classFile] = byClass
						byClass[spec] = { name = okName and name or key, phase = phase }
						local ranks = {}
						for bossIndex in ipairs(content.items) do
							local ok, rows = pcall(itemDB.GetItemTable, itemDB, module, key, bossIndex, 1)
							if ok and type(rows) == "table" then
								local ordered = {}
								for _, row in ipairs(rows) do
									local itemID = type(row) == "table" and row[2]
									if type(itemID) == "number" and itemID > 0 then
										table.insert(ordered, { itemID = itemID, pos = tonumber(row[1]) or #ordered + 1 })
									end
								end
								table.sort(ordered, function(a, b) return a.pos < b.pos end)
								for rank, entry in ipairs(ordered) do
									if not ranks[entry.itemID] or rank < ranks[entry.itemID] then
										ranks[entry.itemID] = rank
									end
								end
							end
						end
						self.ranks[classFile] = self.ranks[classFile] or {}
						if not had then
							count = count + 1
						end
						self.ranks[classFile][spec] = ranks
					end
				end
			end
		end
	end
	self.count = count
	return count
end

--- The ranks to use for a spec: its own list, a class-wide list, else the list of another spec with the same role
--- (AtlasLoot has e.g. only Combat for rogues; Assassination and Subtlety use it).
function Bis:ListFor(classFile, specKey)
	local byClass = self.ranks[classFile]
	if not byClass then
		return nil
	end
	if byClass[specKey] or byClass["*"] then
		return byClass[specKey] or byClass["*"]
	end
	local role
	for _, spec in ipairs(ns.Specs.ForClass(classFile)) do
		if spec.key == specKey then
			role = spec.role
		end
	end
	for _, spec in ipairs(ns.Specs.ForClass(classFile)) do
		if spec.role == role and byClass[spec.key] then
			return byClass[spec.key]
		end
	end
	return nil
end

--- An item's rank on a spec's list (1 = BiS), or nil if it isn't on it.
function Bis:Rank(classFile, specKey, itemID)
	local list = self:ListFor(classFile, specKey)
	return list and list[itemID] or nil
end

--- Every item on the lists of these specs (for the wizard to show BiS items AtlasLoot has no drop for).
function Bis:Items(classFile, specs)
	local out = {}
	for _, spec in ipairs(specs) do
		for itemID in pairs(self:ListFor(classFile, spec.key) or {}) do
			out[itemID] = true
		end
	end
	return out
end

--- Best (lowest) rank across specs, and the text for the item's row: "BiS Holy / #3 Ret".
function Bis:Best(classFile, specs, itemID)
	local best, parts = nil, {}
	for _, spec in ipairs(specs) do
		local rank = self:Rank(classFile, spec.key, itemID)
		if rank then
			best = best and math.min(best, rank) or rank
			table.insert(parts, rank == 1 and ("|cffff8000BiS|r " .. spec.short) or ("#%d %s"):format(rank, spec.short))
		end
	end
	return best, table.concat(parts, " / ")
end
