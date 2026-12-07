local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rodux = require(ReplicatedStorage.Packages.Rodux)

local CraftingActions = {}

CraftingActions.setSession = Rodux.makeActionCreator("setSession", function(session)
	return {
		session = session,
	}
end)

CraftingActions.clearSession = Rodux.makeActionCreator("clearSession", function()
	return {}
end)

-- A station's craft and output slot (CraftingService.StationStateUpdated), see StationCraft
CraftingActions.setStationState = Rodux.makeActionCreator("setStationState", function(blueprintId, state)
	return {
		blueprintId = blueprintId,
		state = state,
	}
end)

return CraftingActions
