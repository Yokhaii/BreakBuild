local Workbench = require(script.Workbench)
local Furnace = require(script.Furnace)
local Inventory = require(script.Inventory)
local ElectricityConfig = require(script.Parent.Parent.Config.ElectricityConfig)

local Recipes = {}
Recipes.All = {}

for id, recipe in pairs(Workbench) do
	Recipes.All[id] = recipe
end

for id, recipe in pairs(Furnace) do
	Recipes.All[id] = recipe
end

for id, recipe in pairs(Inventory) do
	Recipes.All[id] = recipe
end

function Recipes.GetRecipe(recipeId: string)
	return Recipes.All[recipeId]
end

function Recipes.GetRecipesForStation(stationType: string)
	local results = {}
	for id, recipe in pairs(Recipes.All) do
		if recipe.stationType == stationType then
			results[id] = recipe
		end
	end
	return results
end

-- Stations that also craft the backpack (Inventory) recipes
local CRAFTS_INVENTORY_RECIPES = {
	Workbench = true,
}

-- Station tier a recipe needs (recipe.requiredTier, 1 when not set)
function Recipes.GetRequiredTier(recipe): number
	return recipe.requiredTier or 1
end

-- Electric recipe: can't craft without station charge (recipe.needCharge)
function Recipes.NeedsCharge(recipe): boolean
	return recipe.needCharge == true
end

-- Charge one item uses: what an electric recipe needs, or the boost cost of the others
function Recipes.GetChargeCost(recipe): number
	return recipe.chargeCost or ElectricityConfig.DefaultBoostCost
end

-- Craft time of one boosted item: halved, instant when the normal time is short
function Recipes.GetBoostedCraftTime(recipe): number
	local craftTime = recipe.craftTime or 0
	if craftTime < ElectricityConfig.InstantBelow then
		return 0
	end
	return craftTime * ElectricityConfig.BoostTimeMultiplier
end

-- Whether a station can craft this recipe (its own, or a backpack recipe at the Workbench).
-- stationTier: the station's tier; nil = ignore tiers
function Recipes.CanCraftAt(recipe, stationType: string, stationTier: number?): boolean
	local atStation = recipe.stationType == stationType
		or (recipe.stationType == "Inventory" and CRAFTS_INVENTORY_RECIPES[stationType] == true)
	return atStation and (stationTier == nil or Recipes.GetRequiredTier(recipe) <= stationTier)
end

-- Every recipe a station's crafting UI shows (lower tiers included)
function Recipes.GetRecipesUsableAt(stationType: string, stationTier: number?)
	local results = {}
	for id, recipe in pairs(Recipes.All) do
		if Recipes.CanCraftAt(recipe, stationType, stationTier) then
			results[id] = recipe
		end
	end
	return results
end

return Recipes
