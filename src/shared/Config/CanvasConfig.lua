--[[
	CanvasConfig.lua
	Canvases: the building layouts of a player's BuildingZone. See CanvasService.
]]

return {
	-- 2 free canvases (progression) + 1 bought with Robux
	MaxCanvases = 3,
	-- Canvases every player has from the start.
	-- TEMPORARY: 3 to test the feature. Set back to 1 once the progression gives the 2nd one
	-- and the Robux purchase the 3rd (PlayerData.Canvas.Unlocked)
	StartingCanvases = 3,

	-- Seconds between two switches
	SwitchCooldown = 1,

	-- The stand with the canvas buttons: saved in the place on every BuildingZone's Platform
	-- (Platform.CanvasStand), next to the Blueprint table. Model pivot = bottom centre, buttons
	-- facing the pivot's LookVector.
	StandName = "CanvasStand",
	-- Hover label (BuildingController, like the Blueprint table), above BillboardAttach in the stand
	StandDisplayName = "Canvas Stand",
	-- Template (place file only), cloned at runtime on a Platform that has no stand
	StandModelPath = "Assets.CanvasStand",
	-- Where the stand goes, relative to the zone's Platform.Grass: on its top surface, at the edge of
	-- the grass pad Platform.CanvasStandGrass (4 x 8, Grass.CFrame * (12, 0, 2)), right of the
	-- Blueprint table seen from the BuildingArea, its buttons facing the table
	StandOffset = CFrame.new(10.03, 1, 2.22) * CFrame.Angles(0, math.pi / 2, 0),

	-- Button1..ButtonN in the stand: parts pressed down along their -UpVector
	ButtonNameFormat = "Button%d",
	ButtonClickDistance = 16,
	ButtonPressDepth = 0.15,
	ButtonPressTime = 0.08,

	-- Button looks: Active = the canvas shown (stays pressed), Unlocked = can switch to it,
	-- Locked = not owned yet
	ButtonActiveColor = Color3.fromRGB(90, 230, 110),
	ButtonActiveMaterial = Enum.Material.Neon,
	ButtonUnlockedColor = Color3.fromRGB(235, 225, 200),
	ButtonUnlockedMaterial = Enum.Material.SmoothPlastic,
	ButtonLockedColor = Color3.fromRGB(80, 80, 85),
	ButtonLockedMaterial = Enum.Material.SmoothPlastic,

	-- Client notifications
	SwitchedText = "Canvas %d",
	SwitchedColor = Color3.fromRGB(140, 220, 255),
	LockedText = "Canvas %d is locked",
	ErrorColor = Color3.fromRGB(255, 80, 80),
}
