local _, ns = ...

-- Small helpers that build frames from Blizzard's own templates, so everything looks like the default
-- (classic) game UI: parchment window with portrait, red buttons, gold text, standard scroll bars and tabs.
local W = {}
ns.Widgets = W

local function TryCreate(frameType, name, parent, templates)
	for _, template in ipairs(templates) do
		local ok, frame = pcall(CreateFrame, frameType, name, parent, template)
		if ok and frame then
			return frame, template
		end
	end
	return CreateFrame(frameType, name, parent), nil
end
W.TryCreate = TryCreate

--- A movable window with a portrait, title, close button and an inset area (frame.Inset).
function W.Window(name, title, width, height, icon)
	local frame, template = TryCreate("Frame", name, UIParent, { "ButtonFrameTemplate", "BasicFrameTemplateWithInset" })
	frame:SetSize(width, height)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()
	table.insert(UISpecialFrames, name) -- Escape closes it

	if frame.SetTitle then
		frame:SetTitle(title)
	elseif frame.TitleText then
		frame.TitleText:SetText(title)
	end
	if template == "ButtonFrameTemplate" then
		if frame.SetPortraitToAsset then
			frame:SetPortraitToAsset(icon)
		elseif frame.portrait then
			SetPortraitToTexture(frame.portrait, icon)
		end
	end
	if not frame.Inset then
		local inset = CreateFrame("Frame", nil, frame)
		inset:SetPoint("TOPLEFT", 8, -28)
		inset:SetPoint("BOTTOMRIGHT", -8, 28)
		frame.Inset = inset
	end
	return frame
end

function W.Button(parent, text, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width or 110, 22)
	button:SetText(text)
	if onClick then
		button:SetScript("OnClick", onClick)
	end
	return button
end

function W.Check(parent, label, tooltip, onClick)
	local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	check:SetSize(24, 24)
	local text = check.text or check.Text
	if not text then
		text = check:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		text:SetPoint("LEFT", check, "RIGHT", 2, 0)
	end
	text:SetFontObject("GameFontNormalSmall")
	text:SetText(label)
	check.label = text
	check:SetHitRectInsets(0, -text:GetStringWidth() - 4, 0, 0)
	if tooltip then
		check:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(label, 1, 1, 1)
			GameTooltip:AddLine(tooltip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		check:SetScript("OnLeave", GameTooltip_Hide)
	end
	if onClick then
		check:SetScript("OnClick", function(self)
			onClick(self:GetChecked() and true or false)
		end)
	end
	return check
end

function W.EditBox(parent, width, numeric)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	box:SetSize(width, 20)
	box:SetAutoFocus(false)
	box:SetFontObject("ChatFontNormal")
	if numeric then
		box:SetNumeric(true)
		box:SetMaxLetters(3)
	end
	box:SetScript("OnEscapePressed", box.ClearFocus)
	box:SetScript("OnEnterPressed", box.ClearFocus)
	return box
end

function W.Text(parent, font, justify)
	local text = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
	text:SetJustifyH(justify or "LEFT")
	text:SetWordWrap(false)
	return text
end

---------------------------------------------------------------------------
-- A scroll list with a fixed number of reused rows (FauxScrollFrame, the classic way).
-- createRow(list, index) builds a row; updateRow(row, data, index) fills it.
---------------------------------------------------------------------------
local listCount = 0

function W.ScrollList(parent, rowHeight, createRow, updateRow)
	listCount = listCount + 1
	local list = CreateFrame("Frame", nil, parent)
	list.rowHeight = rowHeight
	list.rows = {}
	list.data = {}

	local scroll = CreateFrame("ScrollFrame", "LootRouteScroll" .. listCount, list, "FauxScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, 0)
	scroll:SetPoint("BOTTOMRIGHT", -26, 0)
	list.scroll = scroll

	function list:Refresh()
		local visible = #self.rows
		FauxScrollFrame_Update(scroll, #self.data, visible, rowHeight)
		local offset = FauxScrollFrame_GetOffset(scroll)
		for i = 1, visible do
			local row = self.rows[i]
			local data = self.data[offset + i]
			if data then
				updateRow(row, data, offset + i)
				row:Show()
			else
				row:Hide()
			end
		end
	end

	function list:SetData(data)
		self.data = data or {}
		self:Refresh()
	end

	function list:Layout()
		local height = self:GetHeight()
		local needed = math.max(1, math.floor(height / rowHeight))
		for i = #self.rows + 1, needed do
			local row = createRow(self, i)
			row:SetHeight(rowHeight)
			row:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight)
			row:SetPoint("RIGHT", scroll, "RIGHT", 0, 0)
			self.rows[i] = row
		end
		for i = needed + 1, #self.rows do
			self.rows[i]:Hide()
		end
		for i = #self.rows, needed + 1, -1 do
			self.rows[i] = nil
		end
		self:Refresh()
	end

	scroll:SetScript("OnVerticalScroll", function(self, delta)
		FauxScrollFrame_OnVerticalScroll(self, delta, rowHeight, function() list:Refresh() end)
	end)
	list:SetScript("OnSizeChanged", function(self) self:Layout() end)
	list:SetScript("OnShow", function(self) self:Layout() end)
	return list
end

--- A row highlight like the default UI's list rows.
function W.AddHighlight(row)
	local highlight = row:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	highlight:SetBlendMode("ADD")
	highlight:SetAlpha(0.5)
	return highlight
end

---------------------------------------------------------------------------
-- Item text
---------------------------------------------------------------------------
local requested = {}

--- name (coloured by quality), quality, itemLevel, requiredLevel, icon. name is nil while the client loads it.
function W.ItemInfo(itemID)
	local name, _, quality, itemLevel, minLevel, _, _, _, _, icon = ns.GetItemInfo(itemID)
	if not name then
		if not requested[itemID] then
			requested[itemID] = true
			if C_Item and C_Item.RequestLoadItemDataByID then
				C_Item.RequestLoadItemDataByID(itemID)
			end
		end
		local _, _, _, _, instantIcon = ns.GetItemInfoInstant(itemID)
		return nil, nil, nil, nil, instantIcon
	end
	local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	local colored = color and (color.hex .. name .. "|r") or name
	return colored, quality, itemLevel, minLevel, icon
end

function W.ItemName(itemID)
	return (W.ItemInfo(itemID)) or ("|cff808080item " .. itemID .. "...|r")
end

--- Item name followed by its set tag, e.g. "Soulforge Helm  Paladin T0.5".
function W.ItemNameWithTag(itemID, name)
	local tag = ns.Sets and ns.Sets:Tag(itemID)
	name = name or W.ItemName(itemID)
	return tag and (name .. "  " .. tag) or name
end

function W.SetItemTooltip(owner, itemID)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if GameTooltip.SetItemByID then
		GameTooltip:SetItemByID(itemID)
	else
		GameTooltip:SetHyperlink("item:" .. itemID)
	end
	GameTooltip:Show()
end

-- Item data arrives one item at a time; tell the UI once a burst settles.
local itemInfoPending = false
ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", function()
	if itemInfoPending then
		return
	end
	itemInfoPending = true
	C_Timer.After(0.2, function()
		itemInfoPending = false
		ns:Fire("ITEM_INFO")
	end)
end)

--- Short text for an item's best source, e.g. "Scholomance - Darkmaster Gandling (12%) +2 more".
function W.BestSourceText(itemID)
	local list = ns.Sources:GetRouteSources(itemID)
	if #list == 0 then
		return "|cff808080No drop in AtlasLoot (quest, crafted or world drop?)|r"
	end
	-- The drop with the best rate; a reputation source only if nothing drops it.
	local best
	for _, source in ipairs(list) do
		if source.kind == "drop" and (not best or (source.rate or 0) > (best.rate or 0)) then
			best = source
		end
	end
	best = best or list[1]
	local text = ns.Sources:Describe(best)
	if best.via then
		text = ("Upgrade of %s: %s"):format(W.ItemName(best.via), text)
	end
	if #list > 1 then
		text = text .. (" |cff808080+%d more|r"):format(#list - 1)
	end
	return text
end

function W.Percent(value)
	if value >= 0.995 then
		return "99%+"
	elseif value >= 0.1 then
		return ("%d%%"):format(value * 100 + 0.5)
	end
	return ("%.1f%%"):format(value * 100)
end
