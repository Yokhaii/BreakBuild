local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rodux = require(ReplicatedStorage.Packages.Rodux)

local UIActions = {}

-- Set current frame (for frame switching)
UIActions.setCurrentFrame = Rodux.makeActionCreator("setCurrentFrame", function(frameName)
	return {
		frameName = frameName,
	}
end)

-- Set whether the camera is in first person (for the view toggle button)
UIActions.setFirstPerson = Rodux.makeActionCreator("setFirstPerson", function(isFirstPerson)
	return {
		isFirstPerson = isFirstPerson,
	}
end)

-- Set the left click action shown in the ControlHints (nil = no left click hint)
UIActions.setPrimaryAction = Rodux.makeActionCreator("setPrimaryAction", function(primaryAction)
	return {
		primaryAction = primaryAction,
	}
end)

-- Set whether a blueprint/structure preview is being placed (R hint, touch RotateButton)
UIActions.setPlacingBlueprint = Rodux.makeActionCreator("setPlacingBlueprint", function(isPlacingBlueprint)
	return {
		isPlacingBlueprint = isPlacingBlueprint,
	}
end)

return UIActions
