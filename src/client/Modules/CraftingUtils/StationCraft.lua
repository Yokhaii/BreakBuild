--[=[
	StationCraft
	Reads a station's craft state for the station UIs, the station billboards and the tutorial.
	The state comes from CraftingService.StationStateUpdated and is kept in
	CraftingReducer.StationStates[blueprintId]:
		{
			craft = { recipeId, quantity, doneUnits, boostedUnits?, unitTime, unitElapsed?, paused }?,
			output = { itemName, quantity }?,  -- results waiting in the output slot
			fuel = { itemName, quantity }?,    -- the Furnace's fuel slot (stays between smelts)
			charge = 0..100?,                  -- a Tier 3+ station's charge in percent
			boost = boolean,                   -- the boost switch is ON
			receivedAt = os.clock() when the state arrived,
		}
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Recipes = require(ReplicatedStorage.Shared.Data.Recipes)

local StationCraft = {}

-- Progress of the unit being crafted (0..1) and seconds until it is done (nil while paused)
function StationCraft.GetUnitProgress(state): (number, number?)
	local craft = state and state.craft
	if not craft then return 0, nil end
	if craft.paused or not craft.unitElapsed then return 1, nil end
	if craft.unitTime <= 0 then return 1, 0 end

	local elapsed = craft.unitElapsed + (os.clock() - (state.receivedAt or os.clock()))
	local secsRemaining = math.max(0, craft.unitTime - elapsed)
	return math.clamp(elapsed / craft.unitTime, 0, 1), secsRemaining
end

-- Units not finished yet (a paused unit is finished, it waits for room in the output slot)
function StationCraft.GetUnitsLeft(state): number
	local craft = state and state.craft
	if not craft then return 0 end
	return craft.quantity - craft.doneUnits - (craft.paused and 1 or 0)
end

-- Ingredients still to process, in recipe order: { { itemName, quantity } } (fuel excluded)
function StationCraft.GetRemainingIngredients(state)
	local craft = state and state.craft
	local recipe = craft and Recipes.GetRecipe(craft.recipeId)
	if not recipe then return {} end

	local unitsLeft = StationCraft.GetUnitsLeft(state)
	local ingredients = {}
	for _, input in ipairs(recipe.inputs) do
		if not input.fuelTier and unitsLeft > 0 then
			table.insert(ingredients, { itemName = input.itemName, quantity = input.quantity * unitsLeft })
		end
	end
	return ingredients
end

-- A new craft can start when nothing is crafting and the output slot is empty or holds its result
function StationCraft.CanStart(state, recipe): boolean
	if state and state.craft then return false end
	local output = state and state.output
	return output == nil or output.itemName == recipe.outputs[1].itemName
end

function StationCraft.FormatTime(secs: number): string
	secs = math.ceil(secs)
	local mins = math.floor(secs / 60)
	if mins > 0 then
		return string.format("%d:%02d", mins, secs % 60)
	end
	return string.format("%ds", secs)
end

-- Short status: "3/10 · 4:12", "3/10 · Output full"
function StationCraft.GetStatusText(state): string?
	local craft = state and state.craft
	if not craft then return nil end

	local _, secsRemaining = StationCraft.GetUnitProgress(state)
	local timeText = secsRemaining and StationCraft.FormatTime(secsRemaining) or "Output full"
	return string.format("%d/%d · %s", craft.doneUnits, craft.quantity, timeText)
end

return StationCraft
