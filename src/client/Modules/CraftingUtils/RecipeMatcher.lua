--[=[
	RecipeMatcher
	Utility to match crafting pool items against available recipes.
	Returns matching recipe if pool items exactly match recipe ingredients.
	Fuel inputs ({ fuelTier }) are ignored: the pool only holds ingredients, the Furnace keeps
	its fuel in its own slot (station state fuel).
]=]

local CraftingUtils = {}

-- Aggregate pool items by name
local function aggregatePool(pool)
	local aggregated = {}
	for _, entry in ipairs(pool) do
		if aggregated[entry.itemName] then
			aggregated[entry.itemName] = aggregated[entry.itemName] + entry.quantity
		else
			aggregated[entry.itemName] = entry.quantity
		end
	end
	return aggregated
end

local function getIngredientInputs(recipe)
	local ingredients = {}
	for _, input in ipairs(recipe.inputs or {}) do
		if not input.fuelTier then
			table.insert(ingredients, input)
		end
	end
	return ingredients
end

-- Check if pool matches a recipe's ingredients
local function doesPoolMatchRecipe(poolAggregated, recipe)
	local ingredients = getIngredientInputs(recipe)
	if #ingredients == 0 then
		return false
	end

	local poolItemCount = 0
	for _ in pairs(poolAggregated) do
		poolItemCount = poolItemCount + 1
	end

	-- Must have same number of unique items
	if poolItemCount ~= #ingredients then
		return false
	end

	for _, input in ipairs(ingredients) do
		local poolQuantity = poolAggregated[input.itemName] or 0
		if poolQuantity == 0 then
			return false -- Missing required item
		end
		-- Pool quantity must be exact multiple of recipe requirement
		if poolQuantity % input.quantity ~= 0 then
			return false
		end
	end

	return true
end

-- Calculate max craft count based on pool quantities
local function calculateMaxCraftCount(poolAggregated, recipe)
	local maxCount = 99
	for _, input in ipairs(getIngredientInputs(recipe)) do
		local poolQuantity = poolAggregated[input.itemName] or 0
		local possibleCount = math.floor(poolQuantity / input.quantity)
		maxCount = math.min(maxCount, possibleCount)
	end
	return math.max(1, maxCount)
end

-- Find matching recipe from available recipes
-- preferredRecipeId: optional, checked first to disambiguate recipes with identical inputs
-- Returns: matchedRecipe, maxCraftCount
function CraftingUtils.MatchRecipe(pool, availableRecipes, preferredRecipeId)
	if not pool or #pool == 0 then
		return nil, 1
	end

	local poolAggregated = aggregatePool(pool)

	-- Check preferred recipe first
	if preferredRecipeId and availableRecipes[preferredRecipeId] then
		local recipe = availableRecipes[preferredRecipeId]
		if doesPoolMatchRecipe(poolAggregated, recipe) then
			local maxCount = calculateMaxCraftCount(poolAggregated, recipe)
			return recipe, maxCount
		end
	end

	-- Fallback: try all recipes
	for _, recipe in pairs(availableRecipes) do
		if doesPoolMatchRecipe(poolAggregated, recipe) then
			local maxCount = calculateMaxCraftCount(poolAggregated, recipe)
			return recipe, maxCount
		end
	end

	return nil, 1
end

return CraftingUtils
