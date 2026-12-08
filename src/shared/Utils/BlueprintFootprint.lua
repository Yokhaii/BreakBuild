--[=[
	BlueprintFootprint
	Space taken by a blueprint in its BuildingArea, shared by the placement preview (client)
	and the placement checks (server), so both agree.

	Positions are anchor centers RELATIVE to the BuildingArea origin. Each block takes its
	real size (SprucePlank 2x2x2, Stone 4x4x4...). Rotations are 0/90/180/270 around the
	anchor (BlueprintRotation); a placed blueprint object carries its own (.Rotation).

	Upgrades: a definition with `upgrade = { stationType = "Workbench", tier = 2 }` must be
	placed touching (sharing a face with) a completed station of that type.
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local BlueprintRotation = require(ReplicatedStorage.Shared.Utils.BlueprintRotation)

local BlueprintFootprint = {}

local DEFAULT_BLOCK_SIZE = Vector3.new(4, 4, 4)
local EPSILON = 0.01

local function getBlockSize(blockType)
	local config = ItemData.GetItem(blockType)
	return config and config.blockSize or DEFAULT_BLOCK_SIZE
end

-- One { min, max } box per block of the definition
function BlueprintFootprint.GetBlockBoxes(definition, anchorRelative: Vector3, rotation: number?)
	local boxes = {}
	if not definition or not definition.blocks then
		return boxes
	end

	for _, blockReq in ipairs(definition.blocks) do
		local center = anchorRelative + BlueprintRotation.RotateOffset(blockReq.offset, rotation)
		local half = getBlockSize(blockReq.blockType) / 2
		table.insert(boxes, { min = center - half, max = center + half })
	end
	return boxes
end

-- Bounding box of the whole blueprint
function BlueprintFootprint.GetAABB(definition, anchorRelative: Vector3, rotation: number?): (Vector3, Vector3)
	local boxes = BlueprintFootprint.GetBlockBoxes(definition, anchorRelative, rotation)
	if #boxes == 0 then
		return anchorRelative, anchorRelative
	end

	local minV, maxV = boxes[1].min, boxes[1].max
	for i = 2, #boxes do
		minV = minV:Min(boxes[i].min)
		maxV = maxV:Max(boxes[i].max)
	end
	return minV, maxV
end

-- Do the bounding boxes of two blueprints overlap (touching faces is not overlapping)
function BlueprintFootprint.Overlaps(definitionA, anchorA: Vector3, rotationA: number?, definitionB, anchorB: Vector3, rotationB: number?): boolean
	local minA, maxA = BlueprintFootprint.GetAABB(definitionA, anchorA, rotationA)
	local minB, maxB = BlueprintFootprint.GetAABB(definitionB, anchorB, rotationB)
	return minA.X < maxB.X - EPSILON and maxA.X > minB.X + EPSILON
		and minA.Y < maxB.Y - EPSILON and maxA.Y > minB.Y + EPSILON
		and minA.Z < maxB.Z - EPSILON and maxA.Z > minB.Z + EPSILON
end

-- Two boxes share a face: flush on one axis, overlapping on the other two
local function boxesShareFace(a, b): boolean
	local touchingAxes, overlappingAxes = 0, 0
	for _, axis in { "X", "Y", "Z" } do
		local overlap = math.min(a.max[axis], b.max[axis]) - math.max(a.min[axis], b.min[axis])
		if overlap > EPSILON then
			overlappingAxes += 1
		elseif overlap > -EPSILON then
			touchingAxes += 1
		end
	end
	return touchingAxes == 1 and overlappingAxes == 2
end

-- Does any block of A share a face with any block of B
function BlueprintFootprint.AreTouching(definitionA, anchorA: Vector3, rotationA: number?, definitionB, anchorB: Vector3, rotationB: number?): boolean
	local boxesA = BlueprintFootprint.GetBlockBoxes(definitionA, anchorA, rotationA)
	local boxesB = BlueprintFootprint.GetBlockBoxes(definitionB, anchorB, rotationB)
	for _, a in ipairs(boxesA) do
		for _, b in ipairs(boxesB) do
			if boxesShareFace(a, b) then
				return true
			end
		end
	end
	return false
end

-- The station an upgrade blueprint placed at anchorRelative (turned by rotation) would upgrade, or nil.
-- placedBlueprints: the player's blueprint objects (BlueprintType, RelativePosition, Rotation,
-- Definition, CompletedAt). Only one station is ever returned, even if several touch.
function BlueprintFootprint.FindUpgradeTarget(definition, anchorRelative: Vector3, rotation: number?, placedBlueprints)
	local upgrade = definition and definition.upgrade
	if not upgrade then
		return nil
	end

	for _, blueprint in pairs(placedBlueprints) do
		if blueprint.BlueprintType == upgrade.stationType
			and blueprint.Definition
			and (blueprint.CompletedAt or 0) > 0
			and BlueprintFootprint.AreTouching(definition, anchorRelative, rotation, blueprint.Definition, blueprint.RelativePosition, blueprint.Rotation)
		then
			return blueprint
		end
	end
	return nil
end

-- A station's tier: 1, plus every upgrade tier applied to it IN ORDER (a Tier 3 upgrade
-- without the Tier 2 one does nothing). Only completed upgrades count, so removing one
-- (or moving the station away from it) drops the station back to Tier 1.
function BlueprintFootprint.GetStationTier(station, placedBlueprints): number
	local appliedTiers = {}
	for _, blueprint in pairs(placedBlueprints) do
		local upgrade = blueprint.Definition and blueprint.Definition.upgrade
		if upgrade and upgrade.stationType == station.BlueprintType and (blueprint.CompletedAt or 0) > 0
			and BlueprintFootprint.FindUpgradeTarget(blueprint.Definition, blueprint.RelativePosition, blueprint.Rotation, placedBlueprints) == station
		then
			appliedTiers[upgrade.tier] = true
		end
	end

	local tier = 1
	while appliedTiers[tier + 1] do
		tier += 1
	end
	return tier
end

return BlueprintFootprint
