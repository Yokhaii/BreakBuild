--[[
	ElectricityConfig.lua
	Station charge (Tier 3+ Workbench / Furnace). See CraftingService (Charges, Boosts) and the
	Workbench UI (Electricity slot + boost switch).
]]

return {
	-- The item put into a station's Electricity slot
	ItemName = "Electricity",

	-- Stations get a charge from this tier (Hydraulic Press / Welding Station)
	MinStationTier = 3,

	-- Charge in percent: each Electricity item adds ChargePerItem, up to MaxCharge.
	-- An item is only taken when all of its charge fits (nothing is wasted).
	ChargePerItem = 20,
	MaxCharge = 100,

	-- Recipes with needCharge = true can't craft without charge: each item uses recipe.chargeCost.
	-- Other recipes, with the boost switch ON, use recipe.chargeCost (default DefaultBoostCost) per
	-- boosted item: craft time * BoostTimeMultiplier, instant when the normal time is under InstantBelow.
	DefaultBoostCost = 1,
	BoostTimeMultiplier = 0.5,
	InstantBelow = 10,
}
