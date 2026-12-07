--[=[
	PoolFill
	Recipe clicks at the stations (Workbench, Furnace). The crafting pool (CraftingPoolReducer)
	holds ingredients only; the Furnace keeps its fuel in its own slot, on the server
	(station state fuel, CraftingService AddFuel / RemoveFuel).

	Arrange(recipe, sets) works around what the player already put in: pool items the recipe
	uses stay (up to `sets` crafts), the others go back to the inventory, and the missing
	ingredients are taken from the inventory (as much as there is).
	Items leaving the pool reappear in the inventory through the Inventory sync (server
	inventory minus the pool), items taken are removed from it right away.
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local ItemData = require(ReplicatedStorage.Shared.Data.Items)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Store = require(Client.Rodux.Store)
local CraftingPoolActions = require(Client.Rodux.Actions.CraftingPoolActions)
local InventoryActions = require(Client.Rodux.Actions.InventoryActions)

local HOTBAR_SIZE = 7
local BACKPACK_SIZE = 21
local MAX_SETS = 99

local PoolFill = {}

-- Inventory stacks of an item: { { gridIndex, item } } (grid 1-21 backpack, 22-28 hotbar)
local function getInventoryStacks(itemName)
	local inventoryState = Store:getState().InventoryReducer
	local stacks = {}
	for slot = 1, BACKPACK_SIZE do
		local item = inventoryState.Backpack[slot]
		if item and item.itemName == itemName then
			table.insert(stacks, { gridIndex = slot, item = item })
		end
	end
	for slot = 1, HOTBAR_SIZE do
		local item = inventoryState.Hotbar[slot]
		if item and item.itemName == itemName then
			table.insert(stacks, { gridIndex = BACKPACK_SIZE + slot, item = item })
		end
	end
	return stacks
end

-- How many of the item the inventory shows (the pool's items are not in it)
function PoolFill.CountInInventory(itemName): number
	local total = 0
	for _, stack in ipairs(getInventoryStacks(itemName)) do
		total = total + stack.item.quantity
	end
	return total
end

-- Moves up to `quantity` of the item from the inventory into the pool
function PoolFill.TakeFromInventory(itemName, quantity)
	local remaining = quantity
	for _, stack in ipairs(getInventoryStacks(itemName)) do
		if remaining <= 0 then break end
		local item = stack.item
		local takeAmount = math.min(remaining, item.quantity)

		Store:dispatch(CraftingPoolActions.addToCraftingPool(item.itemName, takeAmount, item.id, stack.gridIndex))
		if takeAmount >= item.quantity then
			Store:dispatch(InventoryActions.removeGridSlot(stack.gridIndex))
		else
			Store:dispatch(InventoryActions.restoreGridSlot(stack.gridIndex, {
				id = item.id,
				itemName = item.itemName,
				quantity = item.quantity - takeAmount,
			}))
		end

		remaining = remaining - takeAmount
	end
end

-- Ingredient quantities for `sets` crafts, by item name (fuel inputs excluded)
function PoolFill.GetIngredientNeeds(recipe, sets)
	local needs = {}
	for _, input in ipairs(recipe.inputs) do
		if not input.fuelTier then
			needs[input.itemName] = (needs[input.itemName] or 0) + input.quantity * sets
		end
	end
	return needs
end

local function getPoolTotals()
	local totals = {}
	for _, entry in ipairs(Store:getState().CraftingPoolReducer.Pool or {}) do
		totals[entry.itemName] = (totals[entry.itemName] or 0) + entry.quantity
	end
	return totals
end

-- Whether the pool and the inventory together hold the ingredients of `sets` crafts
function PoolFill.CanFill(recipe, sets): boolean
	local poolTotals = getPoolTotals()
	for itemName, needed in pairs(PoolFill.GetIngredientNeeds(recipe, sets)) do
		if (poolTotals[itemName] or 0) + PoolFill.CountInInventory(itemName) < needed then
			return false
		end
	end
	return true
end

-- Crafts the pool already covers part of: the most sets any of its ingredients asks for,
-- lowered until the inventory can complete them (at least 1)
function PoolFill.GetSetsToFill(recipe): number
	local poolTotals = getPoolTotals()
	local sets = 1
	for itemName, quantity in pairs(PoolFill.GetIngredientNeeds(recipe, 1)) do
		sets = math.max(sets, math.ceil((poolTotals[itemName] or 0) / quantity))
	end
	sets = math.min(sets, MAX_SETS)
	while sets > 1 and not PoolFill.CanFill(recipe, sets) do
		sets = sets - 1
	end
	return sets
end

-- Keeps the pool items `sets` crafts of the recipe use, puts the rest back, then takes the
-- missing ingredients from the inventory
function PoolFill.Arrange(recipe, sets)
	local needs = PoolFill.GetIngredientNeeds(recipe, sets)
	local pool = Store:getState().CraftingPoolReducer.Pool or {}

	local kept, have = {}, {}
	local changed = false
	for _, entry in ipairs(pool) do
		local room = (needs[entry.itemName] or 0) - (have[entry.itemName] or 0)
		local keep = math.min(math.max(room, 0), entry.quantity)
		if keep > 0 then
			local keptEntry = table.clone(entry)
			keptEntry.quantity = keep
			table.insert(kept, keptEntry)
			have[entry.itemName] = (have[entry.itemName] or 0) + keep
		end
		changed = changed or keep ~= entry.quantity
	end
	if changed then
		Store:dispatch(CraftingPoolActions.setCraftingPool(kept))
	end

	-- In recipe order, so the slots read like the recipe card
	for _, input in ipairs(recipe.inputs) do
		local missing = input.fuelTier == nil and needs[input.itemName] - (have[input.itemName] or 0) or 0
		if missing > 0 then
			PoolFill.TakeFromInventory(input.itemName, missing)
			have[input.itemName] = needs[input.itemName]
		end
	end
end

--|| Furnace fuel ||--

-- Fuel units one item gives for a tier (0 when it is not fuel of that tier)
function PoolFill.GetFuelMultiplier(itemName, fuelTier): number
	local itemConfig = itemName and ItemData.GetItem(itemName)
	if not (itemConfig and itemConfig.fuelValue and itemConfig.fuelValue >= fuelTier) then
		return 0
	end
	return math.floor(itemConfig.fuelValue / fuelTier)
end

-- Fuel units in the station's fuel slot for a tier
function PoolFill.GetStationFuelUnits(stationFuel, fuelTier): number
	if not stationFuel then return 0 end
	return stationFuel.quantity * PoolFill.GetFuelMultiplier(stationFuel.itemName, fuelTier)
end

local function getMaxStack(itemName)
	local itemConfig = ItemData.GetItem(itemName)
	if not itemConfig then return 0 end
	if itemConfig.stackable == false then return 1 end
	return itemConfig.maxStack or 64
end

-- Units the fuel slot can reach with this fuel: what it holds (if it is that fuel) plus the
-- inventory's, within one stack
local function getReachableUnits(itemName, fuelTier, stationFuel)
	local multiplier = PoolFill.GetFuelMultiplier(itemName, fuelTier)
	local inSlot = stationFuel and stationFuel.itemName == itemName and stationFuel.quantity or 0
	local items = math.min(inSlot + PoolFill.CountInInventory(itemName), getMaxStack(itemName))
	return items * multiplier
end

-- Fuel to put in the station for `units` fuel units (one fuel type per craft):
-- the slot's fuel if it (plus the inventory's) covers it, else the cheapest fuel that covers it
-- alone (the slot's fuel goes back to the inventory), else as much of the slot's fuel or of
-- the fuel with the most units. Returns (itemName, quantity to add) or nil.
function PoolFill.PlanFuel(fuelTier, units, stationFuel)
	if PoolFill.GetStationFuelUnits(stationFuel, fuelTier) >= units then return nil end

	local current = stationFuel and PoolFill.GetFuelMultiplier(stationFuel.itemName, fuelTier) > 0
		and stationFuel.itemName or nil

	local function plan(itemName)
		local multiplier = PoolFill.GetFuelMultiplier(itemName, fuelTier)
		local inSlotUnits = itemName == current and PoolFill.GetStationFuelUnits(stationFuel, fuelTier) or 0
		local wanted = math.ceil((units - inSlotUnits) / multiplier)
		local quantity = math.min(wanted, PoolFill.CountInInventory(itemName))
		if quantity <= 0 then return nil end
		return itemName, quantity
	end

	if current and getReachableUnits(current, fuelTier, stationFuel) >= units then
		return plan(current)
	end

	local bestName, bestUnits = nil, 0
	for _, fuel in ipairs(ItemData.GetFuelsByTier(fuelTier)) do
		if fuel.name ~= current then
			local reachable = getReachableUnits(fuel.name, fuelTier, nil)
			if reachable >= units then
				return plan(fuel.name)
			end
			if reachable > bestUnits then
				bestName, bestUnits = fuel.name, reachable
			end
		end
	end

	if current then
		return plan(current)
	end
	if bestName then
		return plan(bestName)
	end
	return nil
end

-- Whether the fuel slot can hold `units` fuel units once topped up from the inventory
function PoolFill.CanFuel(fuelTier, units, stationFuel): boolean
	if PoolFill.GetStationFuelUnits(stationFuel, fuelTier) >= units then return true end
	if stationFuel and getReachableUnits(stationFuel.itemName, fuelTier, stationFuel) >= units then
		return true
	end
	for _, fuel in ipairs(ItemData.GetFuelsByTier(fuelTier)) do
		if getReachableUnits(fuel.name, fuelTier, nil) >= units then
			return true
		end
	end
	return false
end

return PoolFill
