local _, ns = ...
local W = ns.Widgets

-- Step-by-step item picker: your specs, then sources and filters, then one page per slot ("Which heads do you
-- want to farm?"), then a summary. Ticking an item adds it to the wishlist straight away, so Back/Next never lose
-- anything. Slot pages show items for all the specs you picked, each tagged with the specs it suits.
local Wizard = {}
ns.Wizard = Wizard

local ROW_HEIGHT = 34
local MIN_QUALITY = 2 -- uncommon (green) and better

local frame, pages, list, stepText, titleText, hintText, searchBox, backButton, nextButton, countText
local specPage = {}
local setup = {}
local done = {}
local STEP_SPECS, STEP_SETUP, FIRST_SLOT = 0, 1, 2
local step = STEP_SPECS -- then STEP_SETUP, then one step per slot group, then the summary
local candidates = {}
local viewChecks = {} -- per-page "show items for this spec" toggles
local hiddenSpecs = {} -- [spec key] = true: unticked on the slot pages (not saved)

local function NumSlots()
	return #ns.Slots.GROUPS
end

local function LastSlot()
	return FIRST_SLOT + NumSlots() - 1
end

local function SlotGroup()
	if step >= FIRST_SLOT and step <= LastSlot() then
		return ns.Slots.GROUPS[step - FIRST_SLOT + 1]
	end
	return nil
end

-- The chosen specs whose items are shown on the slot pages right now.
local function ViewedSpecs()
	local viewed = {}
	for _, spec in ipairs(ns.Specs.Chosen()) do
		if not hiddenSpecs[spec.key] then
			table.insert(viewed, spec)
		end
	end
	return viewed
end

local function MaxLevel()
	return UnitLevel("player") + (ns.char.settings.levelAbove or 0)
end

local function SourceAllowed(source)
	local settings = ns.char.settings
	local kind = source.place.kind
	if kind == "faction" then
		return settings.reputation
	elseif kind == "raid" then
		return settings.raids
	end
	return settings.dungeons
end

-- Every item in AtlasLoot that fits this slot, your class, and the setup filters.
local function BuildCandidates(group)
	local classFile = select(2, UnitClass("player"))
	local hideOtherSets = ns.char.settings.hideOtherClassSets
	local out = {}
	-- Items with a source, plus set pieces you get by upgrading another item (tier 0.5).
	local itemIDs = {}
	for itemID in pairs(ns.Sources.index) do
		itemIDs[itemID] = true
	end
	for itemID in pairs(ns.Sets.upgradeOf) do
		itemIDs[itemID] = true
	end
	local bisItems = ns.Bis:Items(classFile, ns.Specs.Chosen())
	for itemID in pairs(bisItems) do
		itemIDs[itemID] = true
	end
	for itemID in pairs(itemIDs) do
		-- Only items that are out in the current phase: from a place or boss that is, or with no drop at all
		-- (a BiS item that is crafted or a quest reward).
		local sources = ns.Sources:GetRouteSources(itemID)
		local allowed, anyAvailable = false, false
		for _, source in ipairs(sources) do
			if source.place.available ~= false then
				anyAvailable = true
				allowed = allowed or SourceAllowed(source)
			end
		end
		if bisItems[itemID] and (anyAvailable or #sources == 0) then
			allowed = true -- your specs' BiS items show whatever the source filters say
		end
		if allowed and ns.Sources:ItemAvailable(itemID) then
			local itemGroup, canUse = ns.Slots.Classify(itemID, classFile)
			if itemGroup == group and canUse and not (hideOtherSets and ns.Sets:IsOtherClass(itemID, classFile)) then
				table.insert(out, itemID)
			end
		end
	end
	return out
end

-- Applies the filters that need full item info (loaded on demand), and sorts best first.
local function VisibleItems()
	local maxLevel = MaxLevel()
	local search = searchBox and searchBox:GetText():lower() or ""
	local hideObtained = ns.char.settings.hideObtained
	local chosen = ns.Specs.Chosen()
	local viewed = ViewedSpecs()
	local classFile = select(2, UnitClass("player"))
	local shown, loading = {}, 0
	local info = {}
	for _, itemID in ipairs(candidates) do
		local name, quality, itemLevel, minLevel = W.ItemInfo(itemID)
		-- With specs picked, only items that suit one of the viewed specs (wishlisted items always stay).
		local suited = {}
		local bisRank = ns.Bis:Best(classFile, viewed, itemID)
		if name and #chosen > 0 and not bisRank then
			suited = ns.Specs.SuitedChosen(itemID, viewed) -- nil while the item's stats load
		end
		if not name or not suited then
			loading = loading + 1
		elseif (quality or 0) >= MIN_QUALITY and (minLevel or 0) <= maxLevel
			and (#chosen == 0 or bisRank or #suited > 0 or ns:IsWanted(itemID))
			and (search == "" or name:lower():find(search, 1, true))
			and not (hideObtained and not ns:IsWanted(itemID) and ns.Tracker.Has(itemID)) then
			info[itemID] = { level = itemLevel or 0, minLevel = minLevel or 0, bis = bisRank or math.huge }
			table.insert(shown, itemID)
		end
	end
	table.sort(shown, function(a, b)
		local ia, ib = info[a], info[b]
		if ia.bis ~= ib.bis then
			return ia.bis < ib.bis
		end
		if ia.level ~= ib.level then
			return ia.level > ib.level
		end
		if ia.minLevel ~= ib.minLevel then
			return ia.minLevel > ib.minLevel
		end
		return a < b
	end)
	return shown, loading
end

local function CountWantedInGroup(group)
	local classFile = select(2, UnitClass("player"))
	local count = 0
	for itemID in pairs(ns.char.wishlist) do
		if ns.Slots.Classify(itemID, classFile) == group then
			count = count + 1
		end
	end
	return count
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function CreateRow(parent)
	local row = CreateFrame("Button", nil, parent)
	W.AddHighlight(row)
	row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.check:SetSize(26, 26)
	row.check:SetPoint("LEFT", 2, 0)
	row.check:SetScript("OnClick", function(self)
		ns:SetWanted(row.itemID, self:GetChecked() and true or false)
	end)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(28, 28)
	row.icon:SetPoint("LEFT", row.check, "RIGHT", 4, 0)

	row.level = W.Text(row, "GameFontHighlightSmall", "RIGHT")
	row.level:SetPoint("TOPRIGHT", -6, -4)
	row.name = W.Text(row, "GameFontNormal")
	row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
	row.name:SetPoint("RIGHT", row.level, "LEFT", -6, 0)
	row.specs = W.Text(row, "GameFontNormalSmall", "RIGHT")
	row.specs:SetPoint("BOTTOMRIGHT", -6, 4)
	row.source = W.Text(row, "GameFontHighlightSmall")
	row.source:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
	row.source:SetPoint("RIGHT", row.specs, "LEFT", -6, 0)

	row:SetScript("OnClick", function(self)
		if IsModifiedClick("CHATLINK") then
			local _, link = ns.GetItemInfo(self.itemID)
			if link then
				ChatEdit_InsertLink(link)
			end
			return
		end
		self.check:Click()
	end)
	row:SetScript("OnEnter", function(self)
		W.SetItemTooltip(self, self.itemID)
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	return row
end

local function UpdateRow(row, itemID)
	row.itemID = itemID
	local name, _, itemLevel, minLevel, icon = W.ItemInfo(itemID)
	row.icon:SetTexture(icon)
	row.name:SetText(W.ItemNameWithTag(itemID, name))
	local parts = {}
	if minLevel and minLevel > 1 then
		table.insert(parts, "Req " .. minLevel)
	end
	if itemLevel and itemLevel > 0 then
		table.insert(parts, "iLvl " .. itemLevel)
	end
	row.level:SetText(table.concat(parts, "  "))
	row.source:SetText(W.BestSourceText(itemID))
	local chosen = ns.Specs.Chosen()
	local _, bisText = ns.Bis:Best(select(2, UnitClass("player")), chosen, itemID)
	if bisText ~= "" then
		row.specs:SetText(bisText)
	else
		row.specs:SetText(#chosen > 1 and ns.Specs.Badges(ns.Specs.SuitedChosen(itemID, chosen)) or "")
	end
	row.check:SetChecked(ns:IsWanted(itemID))
end

---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------
local function RefreshList()
	local group = SlotGroup()
	if not list or not group then
		return
	end
	local shown, loading = VisibleItems()
	list:SetData(shown)
	local picked = CountWantedInGroup(group)
	local text = ("%d picked for this slot. %d on your wishlist in total."):format(picked, (ns:WishlistCount()))
	if loading > 0 then
		text = text .. (" |cff808080Loading %d items...|r"):format(loading)
	end
	if #shown == 0 and loading == 0 then
		if ns.Sources.state ~= "ready" then
			text = "|cffff4040" .. ns.Sources:StateText() .. "|r Type /lr debug and send me the result."
		else
			text = "Nothing fits this slot with your filters. Click Next to skip it."
		end
	end
	countText:SetText(text)
end

-- One "show" toggle per chosen spec at the top of the slot pages.
local function LayoutViewChecks()
	local chosen = ns.Specs.Chosen()
	for index, spec in ipairs(chosen) do
		local check = viewChecks[index]
		if not check then
			check = W.Check(pages, "", "Untick to hide items that only suit this spec.", nil)
			check:SetScript("OnClick", function(self)
				hiddenSpecs[self.spec.key] = not self:GetChecked() or nil
				RefreshList()
			end)
			if index == 1 then
				check:SetPoint("LEFT", searchBox, "RIGHT", 16, 0)
			else
				check:SetPoint("LEFT", viewChecks[index - 1].label, "RIGHT", 10, 0)
			end
			viewChecks[index] = check
		end
		check.spec = spec
		check.label:SetText(spec.short)
		check:SetHitRectInsets(0, -check.label:GetStringWidth() - 4, 0, 0)
		check:SetChecked(not hiddenSpecs[spec.key])
		check:SetShown(#chosen > 1)
	end
	for index = #chosen + 1, #viewChecks do
		viewChecks[index]:Hide()
	end
end

local function ShowStep(newStep)
	step = newStep
	local slots = NumSlots()
	local group = SlotGroup()
	specPage.panel:SetShown(step == STEP_SPECS)
	setup.panel:SetShown(step == STEP_SETUP)
	pages:SetShown(group ~= nil)
	done.panel:SetShown(step > LastSlot())
	backButton:SetEnabled(step > STEP_SPECS)
	nextButton:SetEnabled(true)
	nextButton:SetText(step == STEP_SETUP and "Start" or step == LastSlot() and "Finish"
		or step > LastSlot() and "Close" or "Next")

	if step == STEP_SPECS then
		stepText:SetText("Your specs")
		titleText:SetText("Which specs do you want to play?")
		hintText:SetText("Pick one or more. Each slot then shows items for all of them, so you can compare.")
		specPage:Refresh()
	elseif step == STEP_SETUP then
		stepText:SetText("Setup")
		titleText:SetText("What do you want to farm?")
		hintText:SetText("LootRoute will walk you through each slot. Tick the items you want; untick to remove.")
		setup:Refresh()
	elseif group then
		stepText:SetText(("Step %d of %d"):format(step - FIRST_SLOT + 1, slots))
		titleText:SetText(group.label)
		hintText:SetText(("Which %s items do you want to farm? BiS for your specs first, then by item level. "
			.. "Shift-click to link."):format(group.label:lower()))
		searchBox:SetText("")
		LayoutViewChecks()
		candidates = BuildCandidates(group)
		FauxScrollFrame_SetOffset(list.scroll, 0)
		list.scroll:SetVerticalScroll(0)
		RefreshList()
	else
		stepText:SetText("Done")
		titleText:SetText("Your wishlist is ready")
		hintText:SetText("")
		done:Refresh()
	end
end

local function CreateSpecPanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()
	specPage.panel = panel
	specPage.checks = {}

	local intro = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	intro:SetPoint("TOPLEFT", 16, -16)
	intro:SetPoint("RIGHT", -16, 0)
	intro:SetJustifyH("LEFT")
	intro:SetText("Items are matched to specs by their stats: strength and attack power for melee, spell damage "
		.. "for casters, healing and mana regeneration for healers, defense for tanks. Items with only stamina "
		.. "or armour suit every spec.")

	local ROLE_TEXT = {
		strMelee = "Melee: Strength, attack power, hit, crit",
		agiMelee = "Melee: Agility, attack power, hit, crit",
		hunter = "Ranged: Agility, attack power, hit, crit",
		tank = "Tank: Defense, dodge, parry, block, Strength, Agility",
		caster = "Caster: Intellect, spell damage, spell hit and crit",
		healer = "Healer: Intellect, healing, mana per 5, Spirit",
	}

	function specPage:Refresh()
		local classFile = select(2, UnitClass("player"))
		local specs = ns.Specs.ForClass(classFile)
		local selected = ns.char.settings.specs
		for index, spec in ipairs(specs) do
			local entry = self.checks[index]
			if not entry then
				entry = {}
				entry.check = W.Check(panel, "", nil, nil)
				entry.check:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -20 - (index - 1) * 40)
				entry.check.label:SetFontObject("GameFontNormal")
				entry.note = W.Text(panel, "GameFontHighlightSmall")
				entry.note:SetPoint("TOPLEFT", entry.check, "BOTTOMLEFT", 28, 2)
				self.checks[index] = entry
			end
			entry.check.label:SetText(spec.name)
			entry.check:SetHitRectInsets(0, -entry.check.label:GetStringWidth() - 4, 0, 0)
			entry.check:SetChecked(selected[spec.key] == true)
			entry.check:SetScript("OnClick", function(check)
				selected[spec.key] = check:GetChecked() and true or nil
				specPage:UpdateStatus()
			end)
			entry.note:SetText(ROLE_TEXT[spec.role] or "")
			entry.check:Show()
			entry.note:Show()
		end
		for index = #specs + 1, #self.checks do
			self.checks[index].check:Hide()
			self.checks[index].note:Hide()
		end
		self:UpdateStatus()
	end

	specPage.status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	specPage.status:SetPoint("BOTTOMLEFT", 16, 12)
	specPage.status:SetPoint("RIGHT", -16, 0)
	specPage.status:SetJustifyH("LEFT")

	function specPage:UpdateStatus()
		local chosen = ns.Specs.Chosen()
		if #chosen == 0 then
			self.status:SetText("No spec picked: every item your class can wear will be shown.")
		else
			local names = {}
			for _, spec in ipairs(chosen) do
				table.insert(names, spec.name)
			end
			self.status:SetText("Showing items for: |cffffd100" .. table.concat(names, ", ") .. "|r")
		end
	end
end

local function CreateSetupPanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()
	setup.panel = panel
	local settings = ns.char.settings

	local intro = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	intro:SetPoint("TOPLEFT", 16, -16)
	intro:SetPoint("RIGHT", -16, 0)
	intro:SetJustifyH("LEFT")
	intro:SetText("Choose where items may come from. The route ranks places by how many of your items they drop "
		.. "and how often, so a dungeon with three of your items beats one with a single item.")

	local function Option(label, key, tip, anchor, offset)
		local check = W.Check(panel, label, tip, function(checked) settings[key] = checked end)
		check:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offset or -6)
		return check
	end
	local header = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	header:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -18)
	header:SetText("Sources")
	setup.dungeons = Option("Dungeons", "dungeons", "5-player dungeons you can run again and again.", header)
	setup.raids = Option("Raids and world bosses", "raids", "Weekly lockouts; listed separately.", setup.dungeons)
	setup.reputation = Option("Reputation rewards", "reputation", "Items you buy from a faction's quartermaster.",
		setup.raids)

	local filters = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	filters:SetPoint("TOPLEFT", setup.reputation, "BOTTOMLEFT", 0, -18)
	filters:SetText("Filters")

	local levelLabel = W.Text(panel, "GameFontHighlightSmall")
	levelLabel:SetPoint("TOPLEFT", filters, "BOTTOMLEFT", 4, -12)
	levelLabel:SetText("Show items up to")
	local levelBox = W.EditBox(panel, 34, true)
	levelBox:SetPoint("LEFT", levelLabel, "RIGHT", 10, 0)
	local levelHint = W.Text(panel, "GameFontDisableSmall")
	levelHint:SetPoint("LEFT", levelBox, "RIGHT", 8, 0)
	levelBox:SetScript("OnTextChanged", function(self, userInput)
		local value = tonumber(self:GetText())
		if userInput and value then
			settings.levelAbove = math.max(value - UnitLevel("player"), 0)
		end
		levelHint:SetText(("levels above you: %d (you are %d)"):format(settings.levelAbove, UnitLevel("player")))
	end)
	setup.levelBox = levelBox

	local phaseLabel = W.Text(panel, "GameFontHighlightSmall")
	phaseLabel:SetPoint("TOPLEFT", levelLabel, "BOTTOMLEFT", 0, -16)
	phaseLabel:SetText("Current phase")
	local phaseBox = W.EditBox(panel, 34, true)
	phaseBox:SetMaxLetters(1)
	phaseBox:SetPoint("LEFT", phaseLabel, "RIGHT", 10, 0)
	local phaseHint = W.Text(panel, "GameFontDisableSmall")
	phaseHint:SetPoint("TOPLEFT", phaseLabel, "BOTTOMLEFT", 0, -8)
	phaseHint:SetWidth(330)
	phaseHint:SetJustifyH("LEFT")
	phaseHint:SetWordWrap(true)
	phaseBox:SetScript("OnTextChanged", function(self, userInput)
		local value = tonumber(self:GetText())
		if userInput and value and value >= 1 then
			ns.Sources:SetPhase(value)
			phaseHint:SetText(("Shows %s. 9 shows everything."):format(ns.Sources.PhaseText()))
		end
	end)
	setup.phaseBox = phaseBox
	setup.phaseHint = phaseHint

	setup.hideObtained = W.Check(panel, "Hide items I already have", nil,
		function(checked) settings.hideObtained = checked end)
	setup.hideObtained:SetPoint("TOPLEFT", phaseHint, "BOTTOMLEFT", -4, -10)

	setup.hideOtherClassSets = W.Check(panel, "Hide set pieces meant for other classes",
		"Set pieces are tagged with their class and tier (e.g. Paladin T0.5). Dungeon sets can be worn by anyone; "
		.. "tick this to only see your own class's sets.",
		function(checked) settings.hideOtherClassSets = checked end)
	setup.hideOtherClassSets:SetPoint("TOPLEFT", setup.hideObtained, "BOTTOMLEFT", 0, -4)

	setup.status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	setup.status:SetPoint("BOTTOMLEFT", 16, 12)
	setup.status:SetPoint("RIGHT", -16, 0)
	setup.status:SetJustifyH("LEFT")

	function setup:Refresh()
		self.dungeons:SetChecked(settings.dungeons)
		self.raids:SetChecked(settings.raids)
		self.reputation:SetChecked(settings.reputation)
		self.hideObtained:SetChecked(settings.hideObtained)
		self.hideOtherClassSets:SetChecked(settings.hideOtherClassSets)
		self.levelBox:SetText(tostring(MaxLevel()))
		self.phaseBox:SetText(tostring(ns.Sources.CurrentPhase()))
		self.phaseHint:SetText(("Shows %s. 9 shows everything."):format(ns.Sources.PhaseText()))
		local state = ns.Sources.state
		if state == "ready" then
			self.status:SetText("|cff40ff40AtlasLoot " .. ns.Sources:StateText() .. "|r")
		else
			self.status:SetText(ns.Sources:StateText())
		end
		nextButton:SetEnabled(state == "ready")
	end
end

local function CreateDonePanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()
	done.panel = panel
	local text = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	text:SetPoint("TOPLEFT", 16, -20)
	text:SetPoint("RIGHT", -16, 0)
	text:SetJustifyH("LEFT")
	local show = W.Button(panel, "Show my route", 160, function()
		frame:Hide()
		ns.UI:Show("route")
	end)
	show:SetPoint("TOP", text, "BOTTOM", 0, -24)

	function done:Refresh()
		local wanted = ns:WishlistCount()
		local route = ns:BuildRoute()
		local best = route.farm[1] or route.weekly[1]
		local lines = { ("You have %d item%s on your wishlist."):format(wanted, wanted == 1 and "" or "s") }
		if best then
			table.insert(lines, ("Best place to start: |cffffd100%s|r (%d of your items)."):format(
				best.place.name, best.count))
		end
		text:SetText(table.concat(lines, "\n\n"))
	end
end

local function Create()
	frame = W.Window("LootRouteWizard", "LootRoute: choose your items", 560, 560, "Interface\\Icons\\INV_Misc_Bag_10")

	stepText = W.Text(frame, "GameFontDisableSmall")
	stepText:SetPoint("TOPLEFT", 70, -32)
	titleText = W.Text(frame, "GameFontNormalLarge")
	titleText:SetPoint("TOPLEFT", stepText, "BOTTOMLEFT", 0, -2)
	hintText = W.Text(frame, "GameFontHighlightSmall")
	hintText:SetPoint("TOPLEFT", titleText, "BOTTOMLEFT", 0, -4)
	hintText:SetPoint("RIGHT", -16, 0)

	-- Push the inset down to make room for the header.
	frame.Inset:ClearAllPoints()
	frame.Inset:SetPoint("TOPLEFT", 10, -92)
	frame.Inset:SetPoint("BOTTOMRIGHT", -8, 30)

	CreateSpecPanel(frame.Inset)
	CreateSetupPanel(frame.Inset)
	CreateDonePanel(frame.Inset)

	pages = CreateFrame("Frame", nil, frame.Inset)
	pages:SetAllPoints()
	local searchLabel = W.Text(pages, "GameFontNormalSmall")
	searchLabel:SetPoint("TOPLEFT", 10, -12)
	searchLabel:SetText(SEARCH or "Search")
	searchBox = W.EditBox(pages, 180)
	searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 10, 0)
	searchBox:SetScript("OnTextChanged", function() RefreshList() end)
	countText = W.Text(pages, "GameFontHighlightSmall")
	countText:SetPoint("BOTTOMLEFT", 8, 6)
	countText:SetPoint("RIGHT", -8, 0)
	list = W.ScrollList(pages, ROW_HEIGHT, CreateRow, UpdateRow)
	list:SetPoint("TOPLEFT", 4, -36)
	list:SetPoint("BOTTOMRIGHT", -4, 24)

	backButton = W.Button(frame, "Back", 90, function() ShowStep(math.max(step - 1, STEP_SPECS)) end)
	backButton:SetPoint("BOTTOMLEFT", 8, 4)
	nextButton = W.Button(frame, "Next", 90, function()
		if step > LastSlot() then
			frame:Hide()
		else
			ShowStep(step + 1)
		end
	end)
	nextButton:SetPoint("BOTTOMRIGHT", -8, 4)

	local footer = W.Text(frame, "GameFontDisableSmall")
	footer:SetPoint("BOTTOM", 0, 10)
	footer:SetText("Skip a slot with Next; come back any time with /lr wizard.")
end

function Wizard:Open(startStep)
	if not frame then
		Create()
	end
	frame:Show()
	ShowStep(startStep or STEP_SPECS)
	ns.Sources:Build(function()
		if frame:IsShown() then
			ShowStep(step)
		end
	end)
end

ns:On("ITEM_INFO", function()
	if frame and frame:IsShown() then
		RefreshList()
	end
end)
ns:On("WISHLIST_CHANGED", function()
	if frame and frame:IsShown() and SlotGroup() then
		RefreshList()
	end
end)
