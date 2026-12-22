-- Matching items to specs by their stats.
local T = ...
local Specs = T.ns.Specs

local function Set(list)
	local out = {}
	for _, key in ipairs(list) do
		out[key] = true
	end
	return out
end

T.test("specs: every class has its talent trees", function()
	for _, classFile in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK" }) do
		T.eq(#Specs.ForClass(classFile), 3, classFile)
	end
	T.eq(#Specs.ForClass("DRUID"), 4) -- bear and cat split
end)

T.test("specs: stats decide the role", function()
	T.eq(Specs.Suits(Set({ "str", "crit" }), "strMelee"), true)
	T.eq(Specs.Suits(Set({ "str" }), "caster"), false)
	T.eq(Specs.Suits(Set({ "spellPower", "int" }), "caster"), true)
	T.eq(Specs.Suits(Set({ "spellPower", "int" }), "healer"), true)
	T.eq(Specs.Suits(Set({ "healing", "mp5" }), "caster"), false)
	T.eq(Specs.Suits(Set({ "defense" }), "tank"), true)
	T.eq(Specs.Suits(Set({ "defense" }), "strMelee"), false)
	T.eq(Specs.Suits(Set({ "rap" }), "hunter"), true)
	T.eq(Specs.Suits(Set({ "rap" }), "agiMelee"), false)
	-- Only stamina / armour: suits everyone.
	T.eq(Specs.Suits({}, "caster"), true)
	T.eq(Specs.Suits({}, "tank"), true)
end)

T.test("specs: reads Classic 'Equip:' tooltip lines", function()
	local stats = Specs.StatsFromLines({
		"Equip: Increases damage and healing done by magical spells and effects by up to 23.",
		"Equip: Improves your chance to hit with spells by 1%.",
		"Equip: Improves your chance to get a critical strike by 1%.",
		"Equip: Increased Defense +7.",
		"Equip: Restores 4 mana per 5 sec.",
		"Equip: +40 Attack Power.",
		"Equip: +24 ranged Attack Power.",
		"Equip: Increases healing done by spells and effects by up to 44.",
		"Equip: Increases damage done by Shadow spells and effects by up to 30.",
		"+12 Strength",
	})
	for _, stat in ipairs({ "spellPower", "spellHit", "crit", "defense", "mp5", "ap", "rap", "healing", "spellDamage",
		"str" }) do
		T.eq(stats[stat], true, stat)
	end
	T.eq(stats.hit, nil) -- the spell hit line must not count as melee hit
end)

T.test("specs: badges list the specs an item suits", function()
	T.eq(Specs.Badges({ { short = "Prot" }, { short = "Ret" } }), "Prot / Ret")
	T.eq(Specs.Badges(nil), "")
end)
