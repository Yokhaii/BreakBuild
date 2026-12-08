local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rodux = require(ReplicatedStorage.Packages.Rodux)

local defaultState = {
	CurrentFrame = "HUD", -- Current visible frame
	IsFirstPerson = false, -- Camera is in first person (set by CameraController)
	PrimaryAction = nil, -- Left click action for the held item and aimed target (set by ControlHintsController)
	IsPlacingBlueprint = false, -- A blueprint/structure preview can be rotated (set by BlueprintPlacementController)
}

local UIReducer = Rodux.createReducer(defaultState, {
	setCurrentFrame = function(state, action)
		return {
			CurrentFrame = action.frameName,
			IsFirstPerson = state.IsFirstPerson,
			PrimaryAction = state.PrimaryAction,
			IsPlacingBlueprint = state.IsPlacingBlueprint,
		}
	end,

	setFirstPerson = function(state, action)
		return {
			CurrentFrame = state.CurrentFrame,
			IsFirstPerson = action.isFirstPerson,
			PrimaryAction = state.PrimaryAction,
			IsPlacingBlueprint = state.IsPlacingBlueprint,
		}
	end,

	setPrimaryAction = function(state, action)
		return {
			CurrentFrame = state.CurrentFrame,
			IsFirstPerson = state.IsFirstPerson,
			PrimaryAction = action.primaryAction,
			IsPlacingBlueprint = state.IsPlacingBlueprint,
		}
	end,

	setPlacingBlueprint = function(state, action)
		return {
			CurrentFrame = state.CurrentFrame,
			IsFirstPerson = state.IsFirstPerson,
			PrimaryAction = state.PrimaryAction,
			IsPlacingBlueprint = action.isPlacingBlueprint,
		}
	end,
})

return UIReducer
