-- Smoke test: loads every file of the addon with a fake frame API and clicks through the windows.
-- It can't check how things look, only that no Lua error happens along the way.
local T = ...

-- A fake frame: remembers text/shown/scripts, returns harmless defaults for everything else.
local FrameMethods = {}
-- Child regions templates may provide; the fake has none, so the addon's fallbacks are used.
local CHILD_KEYS = { Inset = true, Text = true, TitleText = true, ScrollBar = true, CloseButton = true }
local frameMeta = {
	__index = function(self, key)
		local method = FrameMethods[key]
		if method then
			return method
		end
		if type(key) == "string" and key:match("^[A-Z]") and not CHILD_KEYS[key] then
			return function() return self end -- any other method: no-op, chainable
		end
		return nil
	end,
}
local function NewFrame(parent)
	local frame = setmetatable({ _shown = true, scripts = {}, _text = "", parent = parent, _checked = false }, frameMeta)
	return frame
end
FrameMethods.Show = function(self)
	self._shown = true
	if self.scripts.OnShow then
		self.scripts.OnShow(self)
	end
end
FrameMethods.Hide = function(self)
	local was = self._shown
	self._shown = false
	if was and self.scripts.OnHide then
		self.scripts.OnHide(self)
	end
end
FrameMethods.SetShown = function(self, shown)
	if shown then self:Show() else self:Hide() end
end
FrameMethods.IsShown = function(self) return self._shown end
FrameMethods.IsVisible = function(self) return self._shown end
FrameMethods.SetScript = function(self, name, func) self.scripts[name] = func end
FrameMethods.GetScript = function(self, name) return self.scripts[name] end
FrameMethods.HookScript = function(self, name, func)
	local old = self.scripts[name]
	self.scripts[name] = function(...)
		if old then old(...) end
		func(...)
	end
end
FrameMethods.SetText = function(self, text) self._text = text end
FrameMethods.GetText = function(self) return self._text end
FrameMethods.SetChecked = function(self, checked) self._checked = checked and true or false end
FrameMethods.GetChecked = function(self) return self._checked end
FrameMethods.Click = function(self)
	if self.scripts.OnClick then
		self._checked = not self._checked
		self.scripts.OnClick(self, "LeftButton")
	end
end
-- Real frames get OnSizeChanged once they are anchored; emulate that.
FrameMethods.SetPoint = function(self)
	if self.scripts.OnSizeChanged then
		self.scripts.OnSizeChanged(self)
	end
end
FrameMethods.GetParent = function(self) return self.parent end
FrameMethods.GetHeight = function() return 300 end
FrameMethods.GetWidth = function() return 400 end
FrameMethods.GetStringWidth = function() return 50 end
FrameMethods.GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end
FrameMethods.HasFocus = function() return false end
FrameMethods.GetName = function() return nil end
FrameMethods.CreateFontString = function(self) return NewFrame(self) end
FrameMethods.CreateTexture = function(self) return NewFrame(self) end
FrameMethods.GetVerticalScroll = function() return 0 end

local created = {}
_G.CreateFrame = function(_, name, parent)
	local frame = NewFrame(parent)
	frame._shown = true
	if name then
		_G[name] = frame
	end
	table.insert(created, frame)
	return frame
end
_G.UIParent = NewFrame()
_G.GameTooltip = NewFrame()
_G.ItemRefTooltip = NewFrame()
_G.GameTooltip_Hide = function() end
_G.PlaySound = function() end
_G.SOUNDKIT = {}
_G.PanelTemplates_SelectTab = function() end
_G.PanelTemplates_DeselectTab = function() end
_G.PanelTemplates_TabResize = function() end
_G.SetPortraitToTexture = function() end
_G.IsModifiedClick = function() return false end
_G.ChatEdit_InsertLink = function() end
_G.hooksecurefunc = function() end
_G.GetInstanceInfo = function() return "Stormwind", "none", 0, "", 5, 0, false, 0 end
_G.GetRealZoneText = function() return "" end
_G.GetNumSavedInstances = function() return 0 end
_G.RequestRaidInfo = function() end
_G.Minimap = NewFrame()
_G.Minimap.GetWidth = function() return 140 end
_G.Minimap.GetCenter = function() return 1000, 600 end
_G.Minimap.GetEffectiveScale = function() return 1 end
_G.GetCursorPosition = function() return 1000, 700 end -- straight above the minimap's centre
_G.ITEM_QUALITY_COLORS = { [2] = { hex = "|cff1eff00" }, [3] = { hex = "|cff0070dd" }, [4] = { hex = "|cffa335ee" } }

local offsets = {}
_G.FauxScrollFrame_Update = function() end
_G.FauxScrollFrame_GetOffset = function(frame) return offsets[frame] or 0 end
_G.FauxScrollFrame_SetOffset = function(frame, value) offsets[frame] = value end
_G.FauxScrollFrame_OnVerticalScroll = function(_, _, _, update) update() end

-- Items: a Scholomance helm and an Onyxia helm (warrior can use both), a cloth robe (can't).
local items = {
	[1001] = { name = "Helm A", quality = 3, ilvl = 60, req = 55, loc = "INVTYPE_HEAD", class = 4, sub = 4 },
	[1002] = { name = "Helm B", quality = 4, ilvl = 66, req = 60, loc = "INVTYPE_HEAD", class = 4, sub = 3 },
	[1003] = { name = "Robe", quality = 3, ilvl = 60, req = 55, loc = "INVTYPE_ROBE", class = 4, sub = 1 },
	[1004] = { name = "Mantle", quality = 3, ilvl = 60, req = 58, loc = "INVTYPE_SHOULDER", class = 4, sub = 1 },
}
_G.GetItemInfo = function(id)
	local item = items[id]
	if not item then
		return nil
	end
	return item.name, "|Hitem:" .. id .. "|h[" .. item.name .. "]|h", item.quality, item.ilvl, item.req,
		"", "", 1, item.loc, 134400
end
_G.C_TooltipInfo = { GetItemByID = function() return { lines = {} } end }
local STATS = {
	[1001] = { ITEM_MOD_STRENGTH_SHORT = 10 },          -- arms
	[1002] = { ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 5 }, -- prot
	[1004] = { ITEM_MOD_INTELLECT_SHORT = 8 },           -- neither
}
_G.GetItemStats = function(link) return STATS[tonumber(link:match("item:(%d+)"))] or {} end
_G.C_Item = {
	GetItemInfoInstant = function(id)
		local item = items[id]
		if not item then
			return nil
		end
		return id, "", "", item.loc, 134400, item.class, item.sub
	end,
	GetItemCount = function() return 0 end,
	IsEquippedItem = function() return false end,
	RequestLoadItemDataByID = function() end,
}

-- A tiny AtlasLoot.
local function Content(def, typeName)
	def.GetContentType = function() return typeName end
	def.GetName = function(self) return self.name end
	return def
end
local storage = {
	AtlasLootClassic_DungeonsAndRaids = {
		GetDifficultys = function() return { {} } end,
		GetDifficultyUName = function() return nil end,
		Scholomance = Content({ name = "Scholomance", InstanceID = 289, LevelRange = { 45, 58, 60 },
			items = { { name = "Gandling", npcID = 1, [1] = { { 1, 1001 }, { 2, 1003 } } } } }, "Dungeons"),
		Onyxia = Content({ name = "Onyxia's Lair", InstanceID = 249, LevelRange = { 50, 60, 60 },
			items = { { name = "Ragnaros", npcID = 2, [1] = { { 1, 1002 } } } } }, "40 Raids"),
	},
	AtlasLootClassic_Factions = {
		GetDifficultys = function() return { {} } end,
		GetDifficultyUName = function() return nil end,
		ArgentDawn = Content({ FactionID = 529, name = "Argent Dawn",
			items = { { name = "Honored", [1] = { { 1, "f529rep6" }, { 2, 1004 } } } } }, "Factions"),
	},
}
_G.AtlasLoot = {
	Locales = setmetatable({}, { __index = function(_, k) return k end }),
	Loader = { LoadModule = function() return true end },
	ItemDB = {
		Get = function(_, module) return storage[module] end,
		GetItemTable = function(_, module, key, boss, dif)
			return storage[module][key].items[boss][dif], { "Item" }
		end,
	},
	Data = { Droprate = { GetData = function(_, npc) return npc == 1 and 12 or 20 end } },
}

-- Load the whole addon in .toc order.
local ns = {}
local toc = assert(io.open("LootRoute/LootRoute.toc")):read("*a")
for file in toc:gmatch("[^\r\n]+") do
	if not file:match("^##") and file:match("%.lua$") then
		local chunk = assert(loadfile("LootRoute/" .. file:gsub("\\", "/")))
		chunk("LootRoute", ns)
	end
end

local function Fire(event, ...)
	ns.events.scripts.OnEvent(ns.events, event, ...)
end

T.test("ui: loads and survives login events", function()
	Fire("ADDON_LOADED", "LootRoute")
	Fire("PLAYER_ENTERING_WORLD")
	T.stubs.RunTimers()
	T.ok(ns.char and ns.char.wishlist, "saved variables set up")
end)

T.test("ui: main window opens with an empty wishlist, and both tabs work", function()
	SlashCmdList.LOOTROUTE("")
	T.stubs.RunTimers()
	T.eq(ns.Sources.state, "ready")
	ns.UI:Show("wishlist")
	ns.UI:Show("route")
end)

T.test("ui: wizard walks every page; ticking an item adds it to the wishlist", function()
	ns.Wizard:Open()
	T.stubs.RunTimers()
	local wizard = _G.LootRouteWizard
	T.ok(wizard and wizard._shown, "wizard shown")
	-- Find the Next button by its label and click through to the Head page.
	local nextButton
	for _, frame in ipairs(created) do
		if frame.parent == wizard and (frame._text == "Start" or frame._text == "Next") then
			nextButton = frame
		end
	end
	T.ok(nextButton, "next button")
	-- Spec page: pick Arms and Protection.
	ns.char.settings.specs.arms = true
	ns.char.settings.specs.prot = true
	nextButton.scripts.OnClick(nextButton) -- specs -> setup
	nextButton.scripts.OnClick(nextButton) -- setup -> Head
	-- The Head page should list our two helms (not the robe) - tick the first visible row.
	local ticked = 0
	for _, frame in ipairs(created) do
		if frame._checked == false and frame.scripts.OnClick and frame.parent and frame.parent.itemID then
			frame:Click()
			ticked = ticked + 1
			break
		end
	end
	T.eq(ticked, 1)
	T.eq(ns:WishlistCount(), 1)
	for _ = 1, #ns.Slots.GROUPS + 1 do
		nextButton.scripts.OnClick(nextButton)
	end
end)

T.test("ui: route shows the picked items", function()
	ns:SetWanted(1001, true) -- Scholomance
	ns:SetWanted(1002, true) -- Onyxia
	ns:SetWanted(1004, true) -- Argent Dawn
	ns:SetWanted(4242, true) -- no source
	local route = ns:BuildRoute()
	T.eq(#route.farm, 1)
	T.eq(#route.weekly, 1)
	T.eq(#route.reputation, 1)
	T.eq(#route.unsourced, 1)
	ns.UI:Show("route")
	ns.UI:Show("wishlist")
	SlashCmdList.LOOTROUTE("sources 1001")
	SlashCmdList.LOOTROUTE("help")
	SlashCmdList.LOOTROUTE("debug")
	T.stubs.RunTimers()
	local report = table.concat(ns.Debug.Lines(), "\n")
	T.ok(report:find("Sources: ready", 1, true), report)
	T.ok(report:find("Slots (all/usable/loaded):", 1, true), report)
end)

T.test("ui: looting a wishlist item ticks it off", function()
	_G.C_Item.GetItemCount = function(id) return id == 1002 and 1 or 0 end
	Fire("BAG_UPDATE_DELAYED")
	T.stubs.RunTimers()
	T.ok(ns:IsObtained(1002), "1002 obtained")
	local route = ns:BuildRoute()
	T.eq(#route.weekly, 0)
end)

T.test("ui: a wishlist item in the loot window or a roll plays the chosen sound, once", function()
	local played = {}
	_G.PlaySound = function(id, channel) table.insert(played, id .. ":" .. tostring(channel)) return true end
	ns.Alerts:Reset()
	ns:SetWanted(1001, true)
	_G.GetNumLootItems = function() return 2 end
	_G.GetLootSlotLink = function(slot) return slot == 1 and "|Hitem:5555|h[Junk]|h" or "|Hitem:1001|h[Helm A]|h" end
	Fire("LOOT_READY")
	T.eq(#played, 1)
	T.eq(played[1], "8959:Master") -- raid warning, the default
	Fire("LOOT_OPENED") -- the same drop again: quiet
	T.eq(#played, 1)

	-- Pick another sound in the picker window: it plays as a preview and is used from then on.
	ns.SoundPicker:Toggle()
	ns.Alerts.SetCurrent("READY_CHECK")
	ns:Fire("SOUND_CHANGED")
	ns.Alerts:Reset()
	_G.GetLootRollItemLink = function() return "|Hitem:1001|h[Helm A]|h" end
	Fire("START_LOOT_ROLL", 7)
	T.eq(played[#played], "8960:Master")

	ns.Alerts.SetCurrent("NONE")
	ns.Alerts:Reset()
	local before = #played
	Fire("START_LOOT_ROLL", 8)
	T.eq(#played, before)
	ns.Alerts.SetCurrent("RAID_WARNING")
end)

T.test("ui: /lr phase changes the phase", function()
	SlashCmdList.LOOTROUTE("phase 3")
	T.eq(ns.Sources.CurrentPhase(), 3)
	SlashCmdList.LOOTROUTE("phase 1")
	T.eq(ns.Sources.CurrentPhase(), 1)
	SlashCmdList.LOOTROUTE("sound")
end)

T.test("ui: killing a boss that drops a wishlist item counts a try, once per kill", function()
	ns.Tries:Reset()
	ns:SetWanted(1001, true) -- Gandling (npc 1), not obtained
	ns.char.obtained[1001] = nil
	local before = ns.Tries.Get(1001)
	-- Looting Gandling (npc 1): the loot window says where the loot came from.
	local lootFrom = "Creature-0-1-289-1-1-0000AAAA"
	_G.GetNumLootItems = function() return 1 end
	_G.GetLootSlotLink = function() return "|Hitem:5555|h[Junk]|h" end
	_G.GetLootSourceInfo = function() return lootFrom, 1 end
	Fire("LOOT_OPENED")
	T.eq(ns.Tries.Get(1001), before + 1)
	Fire("ENCOUNTER_END", 1, "Gandling", 1, 5, 1) -- the same kill as an encounter: not counted again
	T.eq(ns.Tries.Get(1001), before + 1)
	lootFrom = "Creature-0-1-289-1-77-0000BBBB" -- a rat
	ns.Tries:Reset()
	Fire("LOOT_OPENED")
	T.eq(ns.Tries.Get(1001), before + 1)
	T.eq(ns.Tries.Text(1001), before == 0 and "1 try" or (before + 1 .. " tries"))

	ns.Tries:Reset() -- a new kill later on, seen only as an encounter
	Fire("ENCOUNTER_END", 1, "Gandling", 1, 5, 1)
	T.eq(ns.Tries.Get(1001), before + 2)
	Fire("ENCOUNTER_END", 1, "Gandling", 1, 5, 0) -- a wipe isn't a try
	T.eq(ns.Tries.Get(1001), before + 2)

	SlashCmdList.LOOTROUTE("tries 1001 7")
	T.eq(ns.Tries.Get(1001), 7)
	SlashCmdList.LOOTROUTE("tries")
	ns.UI:Show("route")
	ns.UI:Show("wishlist")

	-- Obtained items don't count tries any more.
	ns.char.obtained[1001] = time()
	ns.Tries:Reset()
	Fire("ENCOUNTER_END", 1, "Gandling", 1, 5, 1)
	T.eq(ns.Tries.Get(1001), 7)
	T.eq(ns.Tries.NpcID("Player-1-0000ABCD"), nil)
	T.eq(ns.Tries.NpcID("Creature-0-1-289-1-1853-0000ABCD"), 1853)
end)

T.test("ui: the minimap button is off by default and can be turned on, dragged and off again", function()
	T.eq(ns.MinimapButton:IsEnabled(), false)
	T.eq(ns.MinimapButton:Get(), nil)
	SlashCmdList.LOOTROUTE("minimap")
	T.eq(ns.MinimapButton:IsEnabled(), true)
	local button = ns.MinimapButton:Get()
	T.ok(button and button:IsShown(), "shown")
	button.scripts.OnDragStart(button)
	button.scripts.OnUpdate(button)
	button.scripts.OnDragStop(button)
	T.eq(math.floor(ns.db.minimap.angle + 0.5), 90)
	button.scripts.OnEnter(button)
	button.scripts.OnClick(button, "LeftButton")
	button.scripts.OnClick(button, "RightButton")
	ns.MinimapButton:SetEnabled(false)
	T.eq(button:IsShown(), false)
end)

T.test("ui: no file registers events the WoW: Forever client forbids to addons", function()
	local tocText = assert(io.open("LootRoute/LootRoute.toc")):read("*a")
	for file in tocText:gmatch("[^\r\n]+") do
		if not file:match("^##") and file:match("%.lua$") then
			local code = assert(io.open("LootRoute/" .. file:gsub("\\", "/"))):read("*a")
			-- Mentions in comments are fine; a quoted event name means it is registered.
			T.ok(not code:find('"COMBAT_LOG_EVENT', 1, true), file .. " registers the combat log")
		end
	end
end)
