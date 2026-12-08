--[=[
	BlueprintRotation
	A placed blueprint turns around its anchor block (the model's PrimaryPart), on the Y axis
	only, by steps of 90 degrees CLOCKWISE seen from above: rotation = 0 | 90 | 180 | 270.

	Definition offsets, and the filled-slot keys built from them ("x,y,z"), stay in the
	blueprint's own UNROTATED space. Only positions in the BuildingArea are rotated:
	  - RotateOffset:   definition offset -> offset from the anchor in the BuildingArea
	  - UnrotateOffset: offset from the anchor in the BuildingArea -> definition offset
	  - ToCFrame:       the model rotation, matching RotateOffset

	Offsets are swapped as whole numbers (no CFrame math), so they stay exact on the grid.
	Every block is a cube, so a block's size never changes when it turns.
]=]

local BlueprintRotation = {}

BlueprintRotation.Step = 90

-- 0 / 90 / 180 / 270 (what the server accepts from a client)
function BlueprintRotation.IsValid(rotation): boolean
	return type(rotation) == "number" and rotation % BlueprintRotation.Step == 0 and rotation >= 0 and rotation < 360
end

-- Any number to 0 / 90 / 180 / 270 (nil, from saves made before rotation existed, is 0)
function BlueprintRotation.Normalize(rotation): number
	if type(rotation) ~= "number" or rotation ~= rotation then
		return 0
	end
	return (math.round(rotation / BlueprintRotation.Step) % 4) * BlueprintRotation.Step
end

-- The next rotation when the player rotates the preview (always the same direction)
function BlueprintRotation.Next(rotation): number
	return (BlueprintRotation.Normalize(rotation) + BlueprintRotation.Step) % 360
end

function BlueprintRotation.RotateOffset(offset: Vector3, rotation): Vector3
	local normalized = BlueprintRotation.Normalize(rotation)
	if normalized == 90 then
		return Vector3.new(-offset.Z, offset.Y, offset.X)
	elseif normalized == 180 then
		return Vector3.new(-offset.X, offset.Y, -offset.Z)
	elseif normalized == 270 then
		return Vector3.new(offset.Z, offset.Y, -offset.X)
	end
	return offset
end

function BlueprintRotation.UnrotateOffset(offset: Vector3, rotation): Vector3
	return BlueprintRotation.RotateOffset(offset, 360 - BlueprintRotation.Normalize(rotation))
end

function BlueprintRotation.ToCFrame(rotation): CFrame
	return CFrame.Angles(0, -math.rad(BlueprintRotation.Normalize(rotation)), 0)
end

return BlueprintRotation
