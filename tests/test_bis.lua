-- Reading AtlasLoot Forever's BiS lists (AtlasLootClassic_BiS).
local T = ...
local Bis = T.ns.Bis

T.test("bis: list names and keys give class, spec and phase", function()
	local function Parse(name, key)
		local classFile, spec, phase = Bis.ParseList(name, key)
		return ("%s %s %s"):format(tostring(classFile), tostring(spec), tostring(phase))
	end
	T.eq(Parse("Rogue Combat BiS (Phase 0)", "Rogue"), "ROGUE combat 0")
	T.eq(Parse("Paladin Tank BiS (Phase 1)", "PaladinTank"), "PALADIN prot 1")
	T.eq(Parse("Paladin Holy BiS (Phase 0)", "PalHoly"), "PALADIN holy 0")
	T.eq(Parse("Druid Tank BiS (Phase 0)", "DruidTank"), "DRUID bear 0")
	T.eq(Parse("Druid Feral BiS (Phase 0)", "DruidFeral"), "DRUID cat 0")
	T.eq(Parse("Hunter BM BiS (Phase 0)", "HunterBM"), "HUNTER bm 0")
	T.eq(Parse("Warlock Aff BiS (Phase 0)", "WarlockAff"), "WARLOCK affli 0")
	T.eq(Parse("Warrior Fury BiS (Phase 0)", "WarriorFury"), "WARRIOR fury 0")
	T.eq(Parse(nil, "DruidBear"), "DRUID bear 0")
	T.eq(Parse("Something else", "Misc"), "nil nil nil")
end)

-- A fake AtlasLoot with a BiS module in its item database, in AtlasLoot's format: one table per spec, a page per
-- slot, rows { position, itemID }.
local function FakeAtlasLoot()
	local function Content(name, pages)
		local items = {}
		for _, page in ipairs(pages) do
			table.insert(items, { name = page.name, [1] = page.rows })
		end
		return { name = name, items = items, GetName = function(self) return self.name end }
	end
	local storage = {
		AtlasLootClassic_BiS = {
			PalHoly = Content("Paladin Holy BiS (Phase 0)", {
				{ name = "Head", rows = { { 2, 300 }, { 1, 301 }, { 3, 302 } } },
				{ name = "Rings", rows = { { 1, 310 }, { 2, 311 } } },
			}),
			PalRet = Content("Paladin Ret BiS (Phase 0)", { { name = "Head", rows = { { 1, 302 }, { 2, 300 } } } }),
			PalRetOld = Content("Paladin Ret BiS (Phase 1)", { { name = "Head", rows = { { 1, 399 } } } }),
			Rogue = Content("Rogue Combat BiS (Phase 0)", { { name = "Head", rows = { { 1, 500 } } } }),
		},
		AtlasLootClassic_DungeonsAndRaids = { Strat = Content("Stratholme", { { name = "Baron", rows = { { 1, 1 } } } }) },
	}
	return {
		ItemDB = {
			Storage = storage,
			GetItemTable = function(_, module, key, page, dif)
				return storage[module][key].items[page][dif], { "Item" }
			end,
		},
	}
end

T.test("bis: reads ranks per spec, best first by position; a later phase wins", function()
	T.eq(Bis:Build(FakeAtlasLoot()), 3) -- holy, ret, rogue combat (ret's phase 1 replaced phase 0)
	T.eq(Bis:Rank("PALADIN", "holy", 301), 1)
	T.eq(Bis:Rank("PALADIN", "holy", 300), 2)
	T.eq(Bis:Rank("PALADIN", "holy", 311), 2)
	T.eq(Bis:Rank("PALADIN", "ret", 399), 1)
	T.eq(Bis:Rank("PALADIN", "ret", 302), nil) -- that was phase 0
	T.eq(Bis:Rank("PALADIN", "prot", 301), nil) -- no tank list and no other tank spec
	T.eq(Bis:Rank("WARRIOR", "arms", 1), nil)
end)

T.test("bis: a spec without a list uses a same-role spec's list", function()
	T.eq(Bis:Rank("ROGUE", "assa", 500), 1)
	T.eq(Bis:Rank("ROGUE", "sub", 500), 1)
end)

T.test("bis: best rank and row text across chosen specs", function()
	local holy = { key = "holy", short = "Holy" }
	local ret = { key = "ret", short = "Ret" }
	local best, text = Bis:Best("PALADIN", { holy, ret }, 301)
	T.eq(best, 1)
	T.ok(text:find("BiS|r Holy", 1, true), text)
	best, text = Bis:Best("PALADIN", { holy }, 302)
	T.eq(best, 3)
	T.eq(text, "#3 Holy")
	T.eq((Bis:Best("PALADIN", { ret }, 12345)), nil)
	local items = Bis:Items("PALADIN", { holy })
	T.ok(items[300] and items[301] and items[311] and not items[399], "holy's items")
end)
