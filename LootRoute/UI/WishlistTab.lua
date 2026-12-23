local _, ns = ...
local W = ns.Widgets

-- Everything on your wishlist, with the best source of each item. Add by link/ID or a whole set.
local WishlistTab = {}
ns.WishlistTab = WishlistTab

local ROW_HEIGHT = 34
local list, addBox, setsPopup

local function SlotLabel(itemID)
	local group = ns.Slots.Classify(itemID, select(2, UnitClass("player")))
	return group and group.label or ""
end

local function CreateRow(parent)
	local row = CreateFrame("Button", nil, parent)
	W.AddHighlight(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(28, 28)
	row.icon:SetPoint("LEFT", 4, 0)

	row.remove = CreateFrame("Button", nil, row, "UIPanelCloseButton")
	row.remove:SetSize(24, 24)
	row.remove:SetPoint("RIGHT", -2, 0)
	row.remove:SetScript("OnClick", function(self)
		ns:SetWanted(self:GetParent().itemID, false)
	end)
	row.remove:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Remove from wishlist")
		GameTooltip:Show()
	end)
	row.remove:SetScript("OnLeave", GameTooltip_Hide)

	row.status = W.Text(row, "GameFontNormalSmall", "RIGHT")
	row.status:SetPoint("RIGHT", row.remove, "LEFT", -4, 0)

	row.name = W.Text(row, "GameFontNormal")
	row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
	row.name:SetPoint("RIGHT", row.status, "LEFT", -8, 0)
	row.source = W.Text(row, "GameFontHighlightSmall")
	row.source:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
	row.source:SetPoint("RIGHT", row.status, "LEFT", -8, 0)

	row:SetScript("OnEnter", function(self) W.SetItemTooltip(self, self.itemID) end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self)
		if IsModifiedClick("CHATLINK") then
			local _, link = ns.GetItemInfo(self.itemID)
			if link then
				ChatEdit_InsertLink(link)
			end
		end
	end)
	return row
end

local function UpdateRow(row, itemID)
	row.itemID = itemID
	local name, _, _, _, icon = W.ItemInfo(itemID)
	row.icon:SetTexture(icon)
	row.name:SetText(W.ItemNameWithTag(itemID, name))
	local obtained = ns:IsObtained(itemID)
	row.icon:SetDesaturated(obtained)
	local tries = ns.Tries.Text(itemID)
	row.source:SetText(W.BestSourceText(itemID) .. (tries ~= "" and ("  |cffffd100%s|r"):format(tries) or ""))
	if obtained then
		row.status:SetText("|cff40ff40Got it|r")
	else
		row.status:SetText(SlotLabel(itemID))
	end
end

local function AddFromBox()
	local text = addBox:GetText()
	local itemID = ns.ParseItemID(text)
	if itemID and ns.GetItemInfoInstant(itemID) then
		ns:SetWanted(itemID, true)
		addBox:SetText("")
	else
		ns:Print("paste an item link (shift-click an item) or type an item ID.")
	end
	addBox:ClearFocus()
end

---------------------------------------------------------------------------
-- "Add a set" popup: tier and dungeon sets from AtlasLoot's Collections, for your class's armour.
---------------------------------------------------------------------------
local function UsableSets()
	local classFile = select(2, UnitClass("player"))
	local sets = {}
	for _, set in ipairs(ns.Sources.sets) do
		local usable = false
		for _, itemID in ipairs(set.items) do
			local group, canUse = ns.Slots.Classify(itemID, classFile)
			if group and canUse then
				usable = true
				break
			end
		end
		if usable then
			table.insert(sets, set)
		end
	end
	return sets
end

local function CreateSetsPopup(anchor)
	local popup = W.Window("LootRouteSetsPopup", "Add a set", 340, 420, "Interface\\Icons\\INV_Chest_Plate03")
	popup:ClearAllPoints()
	popup:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0)
	local hint = W.Text(popup.Inset, "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", 8, -8)
	hint:SetText("Click a set to add all its pieces.")

	local setList = W.ScrollList(popup.Inset, 22, function(parent)
		local row = CreateFrame("Button", nil, parent)
		W.AddHighlight(row)
		row.text = W.Text(row, "GameFontHighlightSmall")
		row.text:SetPoint("LEFT", 6, 0)
		row.text:SetPoint("RIGHT", -6, 0)
		row:SetScript("OnClick", function(self)
			for _, itemID in ipairs(self.set.items) do
				ns:SetWanted(itemID, true)
			end
			ns:Print(("added %d pieces of %s."):format(#self.set.items, self.set.name))
		end)
		row:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.set.name, 1, 0.82, 0)
			for _, itemID in ipairs(self.set.items) do
				GameTooltip:AddLine(W.ItemName(itemID))
			end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		return row
	end, function(row, set)
		row.set = set
		row.text:SetText(("|cffffd100%s:|r %s"):format(set.group, set.name))
	end)
	setList:SetPoint("TOPLEFT", 4, -26)
	setList:SetPoint("BOTTOMRIGHT", -4, 4)
	popup:SetScript("OnShow", function()
		ns.Sources:Build(function()
			setList:SetData(UsableSets())
		end)
	end)
	return popup
end

---------------------------------------------------------------------------

function WishlistTab:Create(panel)
	local label = W.Text(panel, "GameFontNormalSmall")
	label:SetPoint("TOPLEFT", 10, -14)
	label:SetText("Add item:")

	addBox = W.EditBox(panel, 210)
	addBox:SetPoint("LEFT", label, "RIGHT", 10, 0)
	addBox:SetScript("OnEnterPressed", AddFromBox)
	addBox:SetScript("OnEnter", function(box)
		GameTooltip:SetOwner(box, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Shift-click any item (bags, chat, AtlasLoot) to paste its link here, then press Add.",
			1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	addBox:SetScript("OnLeave", GameTooltip_Hide)

	local addButton = W.Button(panel, "Add", 60, AddFromBox)
	addButton:SetPoint("LEFT", addBox, "RIGHT", 6, 0)

	local setsButton = W.Button(panel, "Add a set...", 100, function()
		setsPopup = setsPopup or CreateSetsPopup(LootRouteFrame)
		setsPopup:SetShown(not setsPopup:IsShown())
	end)
	setsButton:SetPoint("LEFT", addButton, "RIGHT", 6, 0)

	local clearButton = W.Button(panel, "Remove obtained", 120, function()
		for itemID in pairs(ns.char.obtained) do
			ns.char.wishlist[itemID] = nil
			ns.char.obtained[itemID] = nil
		end
		ns:Fire("WISHLIST_CHANGED")
	end)
	clearButton:SetPoint("TOPRIGHT", -8, -10)

	list = W.ScrollList(panel, ROW_HEIGHT, CreateRow, UpdateRow)
	list:SetPoint("TOPLEFT", 4, -40)
	list:SetPoint("BOTTOMRIGHT", -4, 4)

	-- Shift-clicking an item while the box has focus pastes its link into the box.
	hooksecurefunc("ChatEdit_InsertLink", function(link)
		if addBox:HasFocus() and type(link) == "string" and link:find("item:", 1, true) then
			addBox:SetText(link)
		end
	end)
end

function WishlistTab:Refresh()
	if not list then
		return
	end
	local items = {}
	for itemID in pairs(ns.char.wishlist) do
		table.insert(items, itemID)
	end
	-- Still needed first, then by slot order, then by ID.
	local order = {}
	for index, group in ipairs(ns.Slots.GROUPS) do
		order[group.key] = index
	end
	local classFile = select(2, UnitClass("player"))
	local function SortKey(itemID)
		local group = ns.Slots.Classify(itemID, classFile)
		return group and order[group.key] or 99
	end
	table.sort(items, function(a, b)
		local oa, ob = ns:IsObtained(a), ns:IsObtained(b)
		if oa ~= ob then
			return not oa
		end
		local sa, sb = SortKey(a), SortKey(b)
		if sa ~= sb then
			return sa < sb
		end
		return a < b
	end)
	list:SetData(items)
end
