local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rodux = require(ReplicatedStorage.Packages.Rodux)

local defaultState = {
	ActiveSession = nil, -- { blueprintId, stationType, recipes, tier }
	StationStates = {}, -- { [blueprintId]: { craft?, output?, receivedAt } } every station, see StationCraft
}

local CraftingReducer = Rodux.createReducer(defaultState, {
	setSession = function(state, action)
		return {
			ActiveSession = action.session,
			StationStates = state.StationStates,
		}
	end,

	clearSession = function(state, action)
		return {
			ActiveSession = nil,
			StationStates = state.StationStates,
		}
	end,

	setStationState = function(state, action)
		local stationStates = table.clone(state.StationStates)
		stationStates[action.blueprintId] = action.state
		return {
			ActiveSession = state.ActiveSession,
			StationStates = stationStates,
		}
	end,
})

return CraftingReducer
