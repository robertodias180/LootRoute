local _, ns = ...
local W = ns.Widgets

-- The main window: a "Route" tab and a "Wishlist" tab, styled like the default character windows.
local UI = { tabs = {}, panels = {} }
ns.UI = UI

local TAB_ORDER = { "route", "wishlist" }
local TAB_LABELS = { route = "Route", wishlist = "Wishlist" }

local frame

local function SelectTab(key)
	UI.current = key
	for index, tabKey in ipairs(TAB_ORDER) do
		local tab = UI.tabs[index]
		if tabKey == key then
			PanelTemplates_SelectTab(tab)
			UI.panels[tabKey]:Show()
		else
			PanelTemplates_DeselectTab(tab)
			UI.panels[tabKey]:Hide()
		end
	end
	UI:Refresh()
end

local function Create()
	frame = W.Window("LootRouteFrame", "LootRoute", 620, 540, ns.ICON)

	-- Restore the saved position.
	local saved = ns.db and ns.db.frame
	if saved and saved.point then
		frame:ClearAllPoints()
		frame:SetPoint(saved.point, UIParent, saved.relative or saved.point, saved.x or 0, saved.y or 0)
	end
	frame:HookScript("OnDragStop", function(self)
		local point, _, relative, x, y = self:GetPoint()
		if ns.db then
			ns.db.frame = { point = point, relative = relative, x = x, y = y }
		end
	end)

	for index, key in ipairs(TAB_ORDER) do
		local tab, template = W.TryCreate("Button", "LootRouteFrameTab" .. index, frame,
			{ "PanelTabButtonTemplate", "CharacterFrameTabButtonTemplate" })
		tab:SetText(TAB_LABELS[key])
		tab:SetID(index)
		-- Tops lined up (the selected tab is taller). The new tab art sits side by side, the old art overlaps.
		if index == 1 then
			tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 12, 2)
		else
			local gap = template == "PanelTabButtonTemplate" and 3 or -16
			tab:SetPoint("TOPLEFT", UI.tabs[index - 1], "TOPRIGHT", gap, 0)
		end
		tab:SetScript("OnClick", function()
			PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB or 841)
			SelectTab(key)
		end)
		PanelTemplates_TabResize(tab, 0)
		UI.tabs[index] = tab

		local panel = CreateFrame("Frame", nil, frame.Inset)
		panel:SetAllPoints()
		panel:Hide()
		UI.panels[key] = panel
	end

	local wizardButton = W.Button(frame, "Choose items...", 130, function()
		ns.Wizard:Open()
	end)
	wizardButton:SetPoint("BOTTOMRIGHT", -8, 4)
	UI.wizardButton = wizardButton

	local soundButton = ns.SoundPicker:CreateButton(frame)
	soundButton:SetPoint("BOTTOMLEFT", 8, 4)

	local minimapCheck = ns.MinimapButton:CreateCheck(frame)
	minimapCheck:SetPoint("LEFT", soundButton, "RIGHT", 10, 0)

	ns.RouteTab:Create(UI.panels.route)
	ns.WishlistTab:Create(UI.panels.wishlist)

	frame:SetScript("OnShow", function()
		PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839)
		ns.Sources:Build(function() UI:Refresh() end)
		UI:Refresh()
	end)
	frame:SetScript("OnHide", function()
		PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
	end)
	SelectTab("route")
end

function UI:Show(tab)
	if not frame then
		Create()
	end
	frame:Show()
	SelectTab(tab or UI.current or "route")
end

function UI:Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		UI:Show()
	end
end

function UI:Refresh()
	if not frame or not frame:IsShown() then
		return
	end
	local wanted, obtained = ns:WishlistCount()
	if frame.SetTitle then
		frame:SetTitle(("LootRoute  |cffffffff(%d/%d items)|r"):format(obtained, wanted))
	end
	if UI.current == "route" then
		ns.RouteTab:Refresh()
	else
		ns.WishlistTab:Refresh()
	end
end

local function RefreshSoon()
	UI:Refresh()
end
ns:On("WISHLIST_CHANGED", RefreshSoon)
ns:On("SOURCES_READY", RefreshSoon)
ns:On("ITEM_INFO", RefreshSoon)
ns:On("RUNS_CHANGED", RefreshSoon)
ns:On("TRIES_CHANGED", RefreshSoon)
ns:On("LOCKOUTS_CHANGED", RefreshSoon)
