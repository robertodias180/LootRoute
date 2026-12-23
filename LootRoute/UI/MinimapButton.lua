local _, ns = ...

-- An optional button on the minimap's edge (off by default: LootRoute is also in the addons button by the minimap).
-- Left-click opens the window, right-click the item wizard; drag it around the minimap.
local MinimapButton = {}
ns.MinimapButton = MinimapButton

local button

local function Settings()
	return ns.db and ns.db.minimap or { show = false, angle = 200 }
end

local function UpdatePosition()
	local angle = math.rad(Settings().angle or 200)
	local radius = (Minimap:GetWidth() or 140) / 2 + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function OnDragUpdate()
	local centerX, centerY = Minimap:GetCenter()
	local cursorX, cursorY = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	if not centerX or not scale or scale == 0 then
		return
	end
	local dx, dy = cursorX / scale - centerX, cursorY / scale - centerY
	Settings().angle = math.deg(math.atan2(dy, dx)) % 360
	UpdatePosition()
end

local function Create()
	button = CreateFrame("Button", "LootRouteMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local background = button:CreateTexture(nil, "BACKGROUND")
	background:SetSize(20, 20)
	background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	background:SetPoint("TOPLEFT", 7, -5)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetTexture(ns.ICON)
	icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
	icon:SetPoint("TOPLEFT", 7, -6)
	if icon.SetMask then
		pcall(icon.SetMask, icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask") -- round, like other buttons
	end
	button.icon = icon

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", function(_, mouseButton)
		if mouseButton == "RightButton" then
			ns.Wizard:Open()
		else
			ns.UI:Toggle()
		end
	end)
	button:SetScript("OnDragStart", function(self)
		self:LockHighlight()
		self:SetScript("OnUpdate", OnDragUpdate)
	end)
	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
		self:UnlockHighlight()
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("LootRoute", 1, 1, 1)
		local wanted, obtained = ns:WishlistCount()
		GameTooltip:AddLine(("%d of %d wishlist items obtained"):format(obtained, wanted), 1, 0.82, 0)
		GameTooltip:AddLine("Left-click: open or close", 0.8, 0.8, 0.8)
		GameTooltip:AddLine("Right-click: choose items", 0.8, 0.8, 0.8)
		GameTooltip:AddLine("Drag: move around the minimap", 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	UpdatePosition()
end

function MinimapButton:IsEnabled()
	return Settings().show == true
end

--- Shows or hides the button and remembers the choice.
function MinimapButton:SetEnabled(show)
	if ns.db then
		ns.db.minimap.show = show and true or false
	end
	self:Refresh()
	ns:Fire("MINIMAP_CHANGED")
end

function MinimapButton:Refresh()
	if not Minimap then
		return
	end
	if self:IsEnabled() and not button then
		Create()
	end
	if button then
		button:SetShown(self:IsEnabled())
	end
end

function MinimapButton:Get()
	return button
end

ns:On("LOADED", function() MinimapButton:Refresh() end)

--- The "Minimap button" checkbox for the main window's bottom bar.
function MinimapButton:CreateCheck(parent)
	local check = ns.Widgets.Check(parent, "Minimap button",
		"Show a LootRoute button on the edge of the minimap. LootRoute is in the addons button by the minimap either way.",
		function(checked) MinimapButton:SetEnabled(checked) end)
	check:SetChecked(self:IsEnabled())
	ns:On("MINIMAP_CHANGED", function() check:SetChecked(MinimapButton:IsEnabled()) end)
	return check
end
