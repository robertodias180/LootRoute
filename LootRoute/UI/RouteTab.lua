local _, ns = ...
local W = ns.Widgets

-- The ranked route: where to farm first, raids for this week, reputation, and what's not available yet.
local RouteTab = {}
ns.RouteTab = RouteTab

local ROW_HEIGHT = 38
local GREEN, GREY, RED, WHITE = "|cff40ff40", "|cff9d9d9d", "|cffff4040", "|cffffffff"
local KIND_ICON = {
	dungeon = "Interface\\Icons\\INV_Misc_Key_10",
	raid = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
	faction = "Interface\\Icons\\INV_Misc_Note_02",
}

local list, summary

-- The bosses to kill at a place, in the order of its items (best chance first).
local function BossNames(entry)
	local names, seen = {}, {}
	for _, item in ipairs(entry.items) do
		for _, boss in ipairs(item.bosses or {}) do
			local name = boss.trash and "trash" or boss.boss
			if name and not seen[name] then
				seen[name] = true
				table.insert(names, name)
			end
		end
	end
	return table.concat(names, ", ")
end

-- One item's line under its place: which boss drops it and how likely, or the standing that sells it.
local function ItemSourceText(item)
	if item.standing then
		return "at " .. ns.Sources.StandingName(item.standing)
	end
	local bosses = {}
	for _, boss in ipairs(item.bosses or {}) do
		table.insert(bosses, ("%s %s"):format(boss.trash and "Trash" or boss.boss, ns.Sources.RateText(boss.rate)))
	end
	local text = table.concat(bosses, ", ")
	if item.via then
		text = ("%s, then upgrade it from %s"):format(text, W.ItemName(item.via))
	end
	local tries = ns.Tries.Text(item.itemID)
	if tries ~= "" then
		text = ("%s  |cffffd100%s|r"):format(text, tries)
	end
	return text
end

local function EntryTooltip(row, data)
	local entry = data.entry
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetText(entry.place.name, 1, 0.82, 0)
	if entry.place.kind == "faction" then
		GameTooltip:AddLine(("You are %s"):format(ns.Sources.StandingName(entry.current)), 1, 1, 1)
		for _, item in ipairs(entry.items) do
			local reached = entry.current and entry.current >= item.standing
			GameTooltip:AddDoubleLine(W.ItemNameWithTag(item.itemID), ns.Sources.StandingName(item.standing),
				1, 1, 1, reached and 0.25 or 1, reached and 1 or 0.25, 0.25)
		end
	else
		GameTooltip:AddLine(("%s chance of at least one wanted item per run"):format(W.Percent(entry.chanceAny)), 1, 1, 1)
		for _, item in ipairs(entry.items) do
			local bosses = {}
			for _, boss in ipairs(item.bosses) do
				table.insert(bosses, ("%s %s"):format(boss.boss, ns.Sources.RateText(boss.rate)))
			end
			GameTooltip:AddDoubleLine(W.ItemNameWithTag(item.itemID), table.concat(bosses, ", "), 1, 1, 1, 0.8, 0.8, 0.8)
			if item.via then
				GameTooltip:AddLine(("   farm %s, then do its upgrade quest"):format(W.ItemName(item.via)), 0.6, 0.6, 0.6)
			end
		end
		if entry.runs and entry.runs > 0 then
			GameTooltip:AddLine(("Runs so far: %d"):format(entry.runs), 0.6, 0.6, 0.6)
		end
		for _, item in ipairs(entry.items) do
			if not item.known then
				GameTooltip:AddLine("?% = AtlasLoot has no drop rate; LootRoute guesses.", 0.6, 0.6, 0.6, true)
				break
			end
		end
	end
	GameTooltip:Show()
end

local function CreateRow(parent)
	local row = CreateFrame("Button", nil, parent)
	W.AddHighlight(row)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(30, 30)
	row.icon:SetPoint("LEFT", 4, 0)

	row.title = W.Text(row, "GameFontNormal")
	row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
	row.right = W.Text(row, "GameFontHighlightSmall", "RIGHT")
	row.right:SetPoint("TOPRIGHT", -6, -4)
	row.title:SetPoint("RIGHT", row.right, "LEFT", -8, 0)

	row.sub = W.Text(row, "GameFontHighlightSmall")
	row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
	row.subRight = W.Text(row, "GameFontDisableSmall", "RIGHT")
	row.subRight:SetPoint("BOTTOMRIGHT", -6, 4)
	row.sub:SetPoint("RIGHT", row.subRight, "LEFT", -8, 0)

	row.header = W.Text(row, "GameFontNormalLarge")
	row.header:SetPoint("BOTTOMLEFT", 6, 6)
	row.headerNote = W.Text(row, "GameFontDisableSmall")
	row.headerNote:SetPoint("BOTTOMLEFT", row.header, "BOTTOMRIGHT", 8, 1)
	row.line = row:CreateTexture(nil, "ARTWORK")
	row.line:SetHeight(1)
	row.line:SetPoint("BOTTOMLEFT", 4, 2)
	row.line:SetPoint("BOTTOMRIGHT", -4, 2)
	row.line:SetColorTexture(1, 0.82, 0, 0.35)

	row.message = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.message:SetPoint("LEFT", 10, 0)
	row.message:SetPoint("RIGHT", -10, 0)
	row.message:SetJustifyH("LEFT")

	row:SetScript("OnEnter", function(self)
		local data = self.data
		if data and data.entry then
			EntryTooltip(self, data)
		elseif data and data.itemID then
			W.SetItemTooltip(self, data.itemID)
		end
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	return row
end

local function UpdateRow(row, data)
	row.data = data
	local isHeader, isMessage = data.type == "header", data.type == "message"
	local isEntry = not isHeader and not isMessage
	for _, region in ipairs({ row.icon, row.title, row.right, row.sub, row.subRight }) do
		region:SetShown(isEntry)
	end
	row.header:SetShown(isHeader)
	row.headerNote:SetShown(isHeader)
	row.line:SetShown(isHeader)
	row.message:SetShown(isMessage)
	row:EnableMouse(isEntry)

	if isHeader then
		row.header:SetText(data.text)
		row.headerNote:SetText(data.note or "")
		return
	elseif isMessage then
		row.message:SetText(data.text)
		return
	end

	-- Rows are reused: put the icon back where a place row has it.
	row.icon:ClearAllPoints()
	row.icon:SetPoint("LEFT", data.type == "placeItem" and 38 or 4, 0)
	row.icon:SetSize(data.type == "placeItem" and 22 or 30, data.type == "placeItem" and 22 or 30)

	if data.type == "placeItem" then
		local item, owned = data.item, data.owned
		local _, _, _, _, icon = W.ItemInfo(item.itemID)
		row.icon:SetTexture(icon)
		row.icon:SetDesaturated(data.dim and true or false)
		row.title:SetText(W.ItemNameWithTag(item.itemID))
		row.sub:SetText(GREY .. ItemSourceText(item) .. "|r")
		if item.standing then
			local reached = owned and owned >= item.standing
			row.right:SetText(reached and (GREEN .. "can buy|r") or "")
		else
			row.right:SetText(item.chance and ("|cffffd100%s|r"):format(W.Percent(item.chance)) or "")
		end
		row.subRight:SetText("")
		return
	end

	if data.type == "item" or data.type == "upgrade" then
		local _, _, _, _, icon = W.ItemInfo(data.itemID)
		row.icon:SetTexture(icon)
		row.icon:SetDesaturated(false)
		row.title:SetText(W.ItemNameWithTag(data.itemID))
		row.right:SetText("")
		if data.type == "upgrade" then
			row.sub:SetText(("You have %s: do its upgrade quest"):format(W.ItemName(data.via)))
		else
			row.sub:SetText("Not in AtlasLoot's loot tables (quest, crafted or vendor item?)")
		end
		row.subRight:SetText("")
		return
	end

	local entry, place = data.entry, data.entry.place
	row.icon:SetTexture(KIND_ICON[place.kind])
	local dim = data.type == "later" or entry.saved
	row.icon:SetDesaturated(dim and true or false)
	row.title:SetText((data.rank and (WHITE .. data.rank .. ".|r ") or "") .. (dim and GREY or "") .. place.name)
	row.sub:SetText(place.kind == "faction" and "" or ("Kill: " .. BossNames(entry)))

	if place.kind == "faction" then
		row.right:SetText(("%d item%s"):format(entry.count, entry.count == 1 and "" or "s"))
		local you = ns.Sources.StandingName(entry.current)
		if entry.ready > 0 then
			row.subRight:SetText(("%sYou: %s - %d ready to buy|r"):format(GREEN, you, entry.ready))
		else
			row.subRight:SetText(("You: %s"):format(you))
		end
	elseif data.type == "later" then
		if entry.reason == "level" then
			row.right:SetText(("%sNeeds level %d|r"):format(RED, place.levelMin))
		else
			row.right:SetText(GREY .. "Not out yet|r")
		end
		row.subRight:SetText(("%d item%s"):format(entry.count, entry.count == 1 and "" or "s"))
	else
		local per = W.Percent(entry.chanceAny)
		row.right:SetText(("%d item%s  |cffffd100%s|r per run"):format(entry.count, entry.count == 1 and "" or "s", per))
		local notes = {}
		if entry.saved then
			table.insert(notes, RED .. "Saved this week|r")
		elseif place.worldBoss then
			table.insert(notes, "World boss")
		end
		local half = ns.Scoring.RunsForHalf(entry.chanceAny)
		if half and half > 1 and not entry.saved then
			table.insert(notes, ("~%d runs for 50%%"):format(half))
		end
		if entry.runs and entry.runs > 0 then
			table.insert(notes, ("%d run%s done"):format(entry.runs, entry.runs == 1 and "" or "s"))
		end
		row.subRight:SetText(table.concat(notes, " - "))
	end
end

function RouteTab:Create(panel)
	summary = W.Text(panel, "GameFontHighlight")
	summary:SetPoint("TOPLEFT", 10, -10)
	summary:SetPoint("RIGHT", -10, 0)

	local settings = ns.char.settings
	local checks = {
		{ key = "dungeons", label = "Dungeons" },
		{ key = "raids", label = "Raids" },
		{ key = "reputation", label = "Reputation" },
	}
	local previous
	for _, info in ipairs(checks) do
		local check = W.Check(panel, info.label, nil, function(checked)
			settings[info.key] = checked
			RouteTab:Refresh()
		end)
		check:SetChecked(settings[info.key])
		if previous then
			check:SetPoint("LEFT", previous.label, "RIGHT", 16, 0)
		else
			check:SetPoint("TOPLEFT", 6, -30)
		end
		previous = check
	end

	list = W.ScrollList(panel, ROW_HEIGHT, CreateRow, UpdateRow)
	list:SetPoint("TOPLEFT", 4, -58)
	list:SetPoint("BOTTOMRIGHT", -4, 4)
end

local function Section(rows, title, note, entries, kind, numbered)
	if #entries == 0 then
		return
	end
	table.insert(rows, { type = "header", text = title, note = note })
	for index, entry in ipairs(entries) do
		table.insert(rows, { type = kind, entry = entry, rank = numbered and index or nil })
		local dim = kind == "later" or entry.saved
		for _, item in ipairs(entry.items) do
			table.insert(rows, { type = "placeItem", item = item, itemID = item.itemID, dim = dim, owned = entry.current })
		end
	end
end

function RouteTab:Refresh()
	if not list then
		return
	end
	local rows = {}
	local state = ns.Sources.state
	local wanted, obtained = ns:WishlistCount()

	if state ~= "ready" then
		summary:SetText(ns.Sources:StateText())
	elseif wanted == 0 then
		summary:SetText("Your wishlist is empty. Click |cffffd100Choose items...|r to pick what you want, slot by slot.")
	else
		local route = ns:BuildRoute()
		local left = wanted - obtained
		summary:SetText(("%d item%s to go (%d obtained), phase %d. Best places first:"):format(
			left, left == 1 and "" or "s", obtained, ns.Sources.CurrentPhase()))
		if #route.upgrades > 0 then
			table.insert(rows, { type = "header", text = "Ready to upgrade", note = "you have the base piece" })
			for _, upgrade in ipairs(route.upgrades) do
				table.insert(rows, { type = "upgrade", itemID = upgrade.itemID, via = upgrade.via })
			end
		end
		Section(rows, "Farm", "repeatable dungeons, most wanted items first", route.farm, "entry", true)
		Section(rows, "This week", "raids and world bosses", route.weekly, "entry", true)
		Section(rows, "Reputation", "faction rewards", route.reputation, "entry", false)
		Section(rows, "Not yet", "too low level, or not out yet", route.later, "later", false)
		if #route.unsourced > 0 then
			table.insert(rows, { type = "header", text = "No source found", note = "not in AtlasLoot's loot tables" })
			for _, itemID in ipairs(route.unsourced) do
				table.insert(rows, { type = "item", itemID = itemID })
			end
		end
		if #rows == 0 and left == 0 then
			table.insert(rows, { type = "message", text = GREEN .. "You have everything on your wishlist. Nice!|r" })
		elseif #rows == 0 then
			table.insert(rows, { type = "message", text = "Nothing to show with these filters." })
		end
	end
	list:SetData(rows)
end
