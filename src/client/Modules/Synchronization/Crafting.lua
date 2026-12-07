local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Knit = require(ReplicatedStorage.Packages.Knit)
local Store = require(StarterPlayer.StarterPlayerScripts.Client.Rodux.Store)

local Actions = StarterPlayer.StarterPlayerScripts.Client.Rodux.Actions
local CraftingActions = require(Actions.CraftingActions)

local ERROR_COLOR = Color3.fromRGB(255, 80, 80)
local BLUEPRINT_RETRY_DELAY = 0.5
local BLUEPRINT_RETRIES = 10

local Crafting = {}

local function getBlueprint(blueprintId)
	local ctrl = Knit.GetController("BlueprintPlacementController")
	return ctrl and ctrl:GetActiveBlueprint(blueprintId)
end

-- Station billboard. On join the state can arrive before the client blueprint exists: retry.
local function applyToBlueprint(blueprintId, state, attempt)
	local blueprint = getBlueprint(blueprintId)
	if blueprint then
		blueprint:SetCraftState(state)
	elseif attempt < BLUEPRINT_RETRIES then
		task.delay(BLUEPRINT_RETRY_DELAY, function()
			-- Only if no newer state arrived meanwhile
			local current = Store:getState().CraftingReducer.StationStates[blueprintId]
			if current == state then
				applyToBlueprint(blueprintId, state, attempt + 1)
			end
		end)
	end
end

function Crafting:Init()
	local CraftingService = Knit.GetService("CraftingService")

	CraftingService.SessionEnded:Connect(function()
		Store:dispatch(CraftingActions.clearSession())
	end)

	-- (blueprintId, { craft?, output? }): a station's craft or output slot changed
	CraftingService.StationStateUpdated:Connect(function(blueprintId, state)
		state.receivedAt = os.clock()
		Store:dispatch(CraftingActions.setStationState(blueprintId, state))
		applyToBlueprint(blueprintId, state, 0)
	end)

	CraftingService.CraftFailed:Connect(function(reason)
		local TextNotificationController = Knit.GetController("TextNotificationController")
		if TextNotificationController and reason then
			TextNotificationController:Show(reason, ERROR_COLOR)
		end
	end)
end

return Crafting
