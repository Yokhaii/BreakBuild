--[[
	BucketConfig.lua
	Buckets and liquid blocks (Water, Lava). See BucketService / BucketController.
]]

return {
	-- Liquid block parts are in LiquidCollisionGroup, which does not collide with "Default":
	-- players walk through them and the game's usual raycasts (breaking, building, hammer) pass
	-- through them. The bucket raycasts as LiquidQueryCollisionGroup, which hits both.
	LiquidCollisionGroup = "Liquid",
	LiquidQueryCollisionGroup = "LiquidQuery",

	-- Attribute on liquid block parts (set on Assets.BuildingParts.Water / Lava): the liquid's name
	LiquidTypeAttribute = "LiquidType",
	-- Attribute on Breaking Area liquids: their grid key ("x,y,z")
	GlobalLiquidKeyAttribute = "GlobalLiquidKey",

	-- Outside river (parts tagged MobConfig.WaterTag) gives this liquid, endlessly
	RiverLiquid = "Water",

	-- Max distance from the character to the scooped point (same as breaking)
	Range = 24,
	ServerRangeTolerance = 6,

	-- Hover outline while an empty bucket aims at a liquid
	HighlightColor = Color3.fromRGB(255, 255, 255),
	HighlightOutlineTransparency = 0.3,
}
