--[=[
	WaterZones - is a point inside the place's water (the Outside river)
	Water parts are tagged MobConfig.WaterTag in the place (Workspace.GeneratedFloor "Water Block").
	They are non-collidable and CanQuery false, so raycasts go through them: water is found by
	testing whether a point is inside a tagged part's box instead.
	Used by mob habitats (server Navigation/Water) and buckets (scooping river water).
]=]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MobConfig = require(ReplicatedStorage.Shared.Config.MobConfig)

local WaterZones = {}

function WaterZones.IsInWater(position: Vector3): boolean
	for _, part in ipairs(CollectionService:GetTagged(MobConfig.WaterTag)) do
		if part:IsA("BasePart") then
			local localPosition = part.CFrame:PointToObjectSpace(position)
			local half = part.Size / 2
			if math.abs(localPosition.X) <= half.X and math.abs(localPosition.Y) <= half.Y and math.abs(localPosition.Z) <= half.Z then
				return true
			end
		end
	end
	return false
end

return WaterZones
