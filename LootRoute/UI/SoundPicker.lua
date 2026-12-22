local _, ns = ...
local W = ns.Widgets

-- A small window listing the game's sounds: click one to hear it and pick it for wishlist drops.
local SoundPicker = {}
ns.SoundPicker = SoundPicker

local ROW_HEIGHT = 24
local popup, list

local function Create()
	popup = W.Window("LootRouteSoundPopup", "Drop sound", 260, 400, "Interface\\Icons\\INV_Misc_Bell_01")
	local anchor = _G.LootRouteFrame
	if anchor then
		popup:ClearAllPoints()
		popup:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0)
	end

	local hint = W.Text(popup.Inset, "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", 8, -8)
	hint:SetPoint("RIGHT", -8, 0)
	hint:SetWordWrap(true)
	hint:SetText("Played when an item on your wishlist drops. Click one to hear it and pick it.")

	list = W.ScrollList(popup.Inset, ROW_HEIGHT, function(parent)
		local row = CreateFrame("Button", nil, parent)
		W.AddHighlight(row)
		row.mark = row:CreateTexture(nil, "ARTWORK")
		row.mark:SetSize(16, 16)
		row.mark:SetPoint("LEFT", 6, 0)
		row.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		row.text = W.Text(row, "GameFontHighlight")
		row.text:SetPoint("LEFT", row.mark, "RIGHT", 6, 0)
		row.text:SetPoint("RIGHT", -6, 0)
		row:SetScript("OnClick", function(self)
			ns.Alerts.SetCurrent(self.sound.key)
			ns.Alerts.Play(self.sound)
			list:Refresh()
			ns:Fire("SOUND_CHANGED")
		end)
		return row
	end, function(row, sound)
		row.sound = sound
		local selected = ns.Alerts.Current().key == sound.key
		row.mark:SetShown(selected)
		row.text:SetText(selected and ("|cffffd100" .. sound.label .. "|r") or sound.label)
	end)
	list:SetPoint("TOPLEFT", 4, -40)
	list:SetPoint("BOTTOMRIGHT", -4, 4)
	popup:SetScript("OnShow", function()
		list:SetData(ns.Alerts.SOUNDS)
	end)
end

function SoundPicker:Toggle()
	if not popup then
		Create()
	end
	popup:SetShown(not popup:IsShown())
end

--- The "Drop sound: ..." button for the main window's bottom bar.
function SoundPicker:CreateButton(parent)
	local button = W.Button(parent, "", 190, function()
		SoundPicker:Toggle()
	end)
	local function Update()
		button:SetText("Drop sound: " .. ns.Alerts.Current().label)
	end
	Update()
	ns:On("SOUND_CHANGED", Update)
	button:SetScript("OnEnter", function(owner)
		GameTooltip:SetOwner(owner, "ANCHOR_TOP")
		GameTooltip:SetText("Drop sound", 1, 1, 1)
		GameTooltip:AddLine("The sound LootRoute plays when an item on your wishlist drops (loot window or a "
			.. "group roll) or lands in your bags.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	return button
end
