local Workbench = require(script.Workbench)
local Furnace = require(script.Furnace)
local Inventory = require(script.Inventory)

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

-- Whether a station can craft this recipe (its own, or a backpack recipe at the Workbench)
function Recipes.CanCraftAt(recipe, stationType: string): boolean
	return recipe.stationType == stationType
		or (recipe.stationType == "Inventory" and CRAFTS_INVENTORY_RECIPES[stationType] == true)
end

-- Every recipe a station's crafting UI shows
function Recipes.GetRecipesUsableAt(stationType: string)
	local results = {}
	for id, recipe in pairs(Recipes.All) do
		if Recipes.CanCraftAt(recipe, stationType) then
			results[id] = recipe
		end
	end
	return results
end

return Recipes
