local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local BlueprintDefinitions = require(ReplicatedStorage.Shared.Data.Blueprints)

local PassiveBlueprint = {}

local RETURN_COLOR = Color3.fromRGB(140, 220, 120)
local DEFAULT_FOUND_TEXT = "Your bird brought back %s!"
local DEFAULT_OFFLINE_TEXT = "While you were away, your bird brought back %s!"

local function getBlueprint(blueprintId)
	local ctrl = Knit.GetController("BlueprintPlacementController")
	return ctrl and ctrl:GetActiveBlueprint(blueprintId)
end

function PassiveBlueprint:Init()
	local PassiveBlueprintService = Knit.GetService("PassiveBlueprintService")
	local TextNotificationController = Knit.GetController("TextNotificationController")

	-- Drive the in-world billboards (timer + loot waiting, fuel left)
	PassiveBlueprintService.StateUpdated:Connect(function(blueprintId, state)
		local blueprint = getBlueprint(blueprintId)
		if blueprint and blueprint.SetPassiveState then
			blueprint:SetPassiveState(state)
		end
	end)

	-- (blueprintId, items, wasOffline, blueprintType): the bird came back, the Driller dug something up...
	-- Texts come from the definition (passive.foundText / offlineText, "%s" = what was found).
	-- Looked up by type: the blueprint may not be loaded here (other canvas, still joining)
	PassiveBlueprintService.ItemsReturned:Connect(function(blueprintId, items, wasOffline, blueprintType)
		local definition = BlueprintDefinitions.GetDefinition(blueprintType)
		local passive = definition and definition.passive
		local foundText = passive and passive.foundText or DEFAULT_FOUND_TEXT
		local offlineText = passive and passive.offlineText or DEFAULT_OFFLINE_TEXT

		local text
		if wasOffline then
			text = string.format(offlineText, string.format("%d item%s", #items, #items > 1 and "s" or ""))
		elseif #items == 1 then
			local itemConfig = ItemData.GetItem(items[1].itemName)
			local displayName = itemConfig and itemConfig.displayName or items[1].itemName
			text = string.format(foundText, string.format("%d %s", items[1].quantity, displayName))
		else
			text = string.format(foundText, string.format("%d items", #items))
		end
		TextNotificationController:Show(text, RETURN_COLOR)
	end)
end

return PassiveBlueprint
