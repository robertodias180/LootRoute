local _, ns = ...

-- Adds a line to item tooltips for items on your wishlist.
local function AddLine(tooltip, itemID)
	if not itemID or not ns:IsWanted(itemID) then
		return
	end
	local tag = ns.Sets and ns.Sets:Tag(itemID)
	local text = ns.COLOR .. "LootRoute:|r on your wishlist" .. (tag and (" - " .. tag) or "")
	local tries = ns.Tries and ns.Tries.Text(itemID) or ""
	if ns:IsObtained(itemID) then
		text = text .. (tries ~= "" and (" (obtained after %s)"):format(tries) or " (obtained)")
	elseif tries ~= "" then
		text = text .. " - " .. tries
	end
	tooltip:AddLine(text)
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType and TooltipDataProcessor.AddTooltipPostCall then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if tooltip == GameTooltip or tooltip == ItemRefTooltip then
			AddLine(tooltip, data and data.id)
		end
	end)
else
	local function OnTooltipSetItem(tooltip)
		local _, link = tooltip:GetItem()
		AddLine(tooltip, ns.ParseItemID(link))
	end
	GameTooltip:HookScript("OnTooltipSetItem", OnTooltipSetItem)
	ItemRefTooltip:HookScript("OnTooltipSetItem", OnTooltipSetItem)
end
