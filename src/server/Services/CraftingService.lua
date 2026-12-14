local Knit = require(game:GetService("ReplicatedStorage").Packages.Knit)
local Signal = require(game:GetService("ReplicatedStorage").Packages.Signal)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Recipes = require(ReplicatedStorage.Shared.Data.Recipes)
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local ElectricityConfig = require(ReplicatedStorage.Shared.Config.ElectricityConfig)

local BlueprintService
local InventoryService
local DataService
local DroppedItemService

local CraftingService = Knit.CreateService({
	Name = "CraftingService",
	Client = {
		SessionStarted = Knit.CreateSignal(),
		SessionEnded = Knit.CreateSignal(),
		-- (reason, blueprintId?) a craft request or a collect was refused
		CraftFailed = Knit.CreateSignal(),
		-- (blueprintId, state) a station's craft or output slot changed, see getStationState
		StationStateUpdated = Knit.CreateSignal(),
	},

	-- Server-side: fired for each crafted item the player receives. (player, itemName, quantity)
	-- Station results count when they are collected from the output slot.
	ItemCrafted = Signal.new(),
})

local CRAFT_COOLDOWN = 0.3

local HOTBAR_SIZE = 7
local BACKPACK_SIZE = 21

-- UI session state only — which station the player currently has open.
-- { [Player]: { blueprintId, stationType } }
local sessions = {}

local lastCraftTime = {}

-- Timer of each running station craft: { [Player]: { [blueprintId]: thread } }
local craftTimers = {}

--|| Private Functions ||--

local function findItemsByName(inventory, itemName: string): (number, {{id: string, quantity: number}})
	local total = 0
	local sources = {}

	for slot = 1, HOTBAR_SIZE do
		local item = inventory.Hotbar[slot]
		if item and item.itemName == itemName then
			total = total + item.quantity
			table.insert(sources, { id = item.id, quantity = item.quantity })
		end
	end

	for slot = 1, BACKPACK_SIZE do
		local item = inventory.Backpack[tostring(slot)]
		if item and item.itemName == itemName then
			total = total + item.quantity
			table.insert(sources, { id = item.id, quantity = item.quantity })
		end
	end

	return total, sources
end

-- Fuel stacks usable for requiredTier, cheapest fuel first (same order as ItemData.GetFuelsByTier).
-- reserved: optional { [itemName] = quantity } kept out of the fuel (an item that is also an ingredient).
-- onlyItemName: optional, only stacks of that fuel (a craft burns a single fuel type)
local function findFuelByTier(inventory, requiredTier: number, reserved: {[string]: number}?, onlyItemName: string?): (number, {{id: string, quantity: number, multiplier: number}})
	local reservedLeft = table.clone(reserved or {})
	local stacks = {}

	local function addStack(item)
		if not item then return end
		if onlyItemName and item.itemName ~= onlyItemName then return end
		local itemDef = ItemData.GetItem(item.itemName)
		if not (itemDef and itemDef.fuelValue and itemDef.fuelValue >= requiredTier) then return end

		local skipped = math.min(reservedLeft[item.itemName] or 0, item.quantity)
		reservedLeft[item.itemName] = (reservedLeft[item.itemName] or 0) - skipped
		if item.quantity - skipped > 0 then
			table.insert(stacks, { item = item, itemDef = itemDef, quantity = item.quantity - skipped })
		end
	end

	for slot = 1, HOTBAR_SIZE do
		addStack(inventory.Hotbar[slot])
	end
	for slot = 1, BACKPACK_SIZE do
		addStack(inventory.Backpack[tostring(slot)])
	end

	table.sort(stacks, function(a, b)
		if a.itemDef.fuelValue ~= b.itemDef.fuelValue then
			return a.itemDef.fuelValue < b.itemDef.fuelValue
		end
		return a.itemDef.name < b.itemDef.name
	end)

	local effectiveTotal = 0
	local sources = {}
	for _, stack in ipairs(stacks) do
		local multiplier = math.floor(stack.itemDef.fuelValue / requiredTier)
		effectiveTotal = effectiveTotal + (stack.quantity * multiplier)
		table.insert(sources, { id = stack.item.id, quantity = stack.quantity, multiplier = multiplier })
	end

	return effectiveTotal, sources
end

-- Ingredient quantities a recipe needs, by item name (fuel inputs excluded)
local function getIngredientNeeds(recipe, quantity: number): {[string]: number}
	local needs = {}
	for _, input in ipairs(recipe.inputs) do
		if not input.fuelTier then
			needs[input.itemName] = (needs[input.itemName] or 0) + input.quantity * quantity
		end
	end
	return needs
end

-- The single fuel item a craft burns from the inventory (older saved crafts only, station
-- crafts burn the station's fuel): the cheapest fuel that covers the whole need on its own
local function chooseFuelItem(inventory, fuelInput, quantity: number, reserved): string?
	local needed = fuelInput.quantity * quantity
	for _, fuel in ipairs(ItemData.GetFuelsByTier(fuelInput.fuelTier)) do
		if findFuelByTier(inventory, fuelInput.fuelTier, reserved, fuel.name) >= needed then
			return fuel.name
		end
	end
	return nil
end

-- includeFuel: fuel inputs come from the inventory too (station crafts burn the station's fuel instead)
local function hasRequiredInputs(player: Player, recipe, quantity: number, includeFuel: boolean?): (boolean, string?)
	local inventory = InventoryService:GetInventory(player)
	if not inventory then return false, "Cannot access inventory" end

	-- Ingredients are kept out of the fuel count (Log for Charcoal, Coal for Steel)
	local ingredientNeeds = getIngredientNeeds(recipe, quantity)

	for _, input in ipairs(recipe.inputs) do
		local needed = input.quantity * quantity
		if input.fuelTier then
			if not includeFuel then continue end
			-- One fuel type per craft
			local fuelItem = chooseFuelItem(inventory, input, quantity, ingredientNeeds)
			local total = fuelItem and findFuelByTier(inventory, input.fuelTier, ingredientNeeds, fuelItem) or 0
			if total < needed then
				return false, string.format("Missing Tier %d fuel (need %d, have %d)", input.fuelTier, needed, total)
			end
		else
			local total = findItemsByName(inventory, input.itemName)
			if total < needed then
				return false, string.format("Missing %s (need %d, have %d)", input.itemName, needed, total)
			end
		end
	end

	return true
end

local function removeInputs(player: Player, recipe, quantity: number, includeFuel: boolean?): boolean
	local inventory = InventoryService:GetInventory(player)
	if not inventory then return false end

	-- Ingredients first, then fuel from what is left
	local orderedInputs = {}
	for _, input in ipairs(recipe.inputs) do
		if not input.fuelTier then table.insert(orderedInputs, input) end
	end
	for _, input in ipairs(recipe.inputs) do
		if input.fuelTier and includeFuel then table.insert(orderedInputs, input) end
	end

	for _, input in ipairs(orderedInputs) do
		local remaining = input.quantity * quantity

		if input.fuelTier then
			-- Ingredients are already out: burn one fuel type from what is left
			local fuelItem = chooseFuelItem(inventory, input, quantity, nil)
			local sources = {}
			if fuelItem then
				local _, fuelSources = findFuelByTier(inventory, input.fuelTier, nil, fuelItem)
				sources = fuelSources
			end
			for _, source in ipairs(sources) do
				if remaining <= 0 then break end
				local effectivePerUnit = source.multiplier
				local unitsNeeded = math.ceil(remaining / effectivePerUnit)
				local toRemove = math.min(unitsNeeded, source.quantity)
				InventoryService:RemoveItem(player, source.id, toRemove)
				remaining = remaining - (toRemove * effectivePerUnit)
			end
		else
			local _, sources = findItemsByName(inventory, input.itemName)
			for _, source in ipairs(sources) do
				if remaining <= 0 then break end
				local toRemove = math.min(remaining, source.quantity)
				InventoryService:RemoveItem(player, source.id, toRemove)
				remaining = remaining - toRemove
			end
		end

		if remaining > 0 then return false end
	end

	return true
end

local function addOutputs(player: Player, recipe, quantity: number): boolean
	for _, output in ipairs(recipe.outputs) do
		local success = InventoryService:AddItem(player, output.itemName, output.quantity * quantity)
		if not success then return false end
		CraftingService.ItemCrafted:Fire(player, output.itemName, output.quantity * quantity)
	end
	return true
end

--|| Station Crafting ||--
-- A station (Workbench, Furnace...) runs one craft at a time; stations craft in parallel.
-- Inputs are taken when the craft starts. Every craftTime seconds one unit finishes and its
-- result goes into the station's output slot (one stack). The player takes the results out by
-- hand (CollectOutput). When the output slot is full the craft pauses until there is room.
--
-- Saved in PlayerData.Crafting, updated in place (the source of truth):
--   ActiveCrafts[blueprintId] = { recipeId, quantity, doneUnits, unitStartedAt }
--     unitStartedAt: os.time() the current unit started, nil while paused (unit done, output full)
--   Outputs[blueprintId] = { itemName, quantity }
--   Fuels[blueprintId] = { itemName, quantity }  -- the Furnace's fuel slot (one fuel type, one stack),
--     filled by the player (AddFuel), stays there until burned or taken out (RemoveFuel)
--   Charges[blueprintId] = 0..100  -- a Tier 3+ station's charge in percent (AddCharge: Electricity
--     items, never given back). Lost when the station drops below Tier 3 or is picked up.
--   Boosts[blueprintId] = true     -- the boost switch is ON (SetBoost)
--   ActiveCrafts[...].boostedUnits: the first N units use the boosted craft time (charge paid upfront)

local function getCraftingData(player: Player)
	local playerData = DataService:GetData(player)
	if not playerData then return nil end
	local crafting = playerData.Crafting
	crafting.ActiveCrafts = crafting.ActiveCrafts or {}
	crafting.Outputs = crafting.Outputs or {}
	crafting.Fuels = crafting.Fuels or {}
	crafting.Charges = crafting.Charges or {}
	crafting.Boosts = crafting.Boosts or {}
	return crafting
end

local function getMaxStack(itemName: string): number
	local itemConfig = ItemData.GetItem(itemName)
	if not itemConfig then return 0 end
	if itemConfig.stackable == false then return 1 end
	return itemConfig.maxStack or 64
end

-- Whether the station's output slot can take `quantity` more of itemName
local function outputHasRoom(crafting, blueprintId: string, itemName: string, quantity: number): boolean
	local output = crafting.Outputs[blueprintId]
	if output and output.itemName ~= itemName then return false end
	return (output and output.quantity or 0) + quantity <= getMaxStack(itemName)
end

local function addToOutput(crafting, blueprintId: string, itemName: string, quantity: number)
	local output = crafting.Outputs[blueprintId]
	if output then
		output.quantity = output.quantity + quantity
	else
		crafting.Outputs[blueprintId] = { itemName = itemName, quantity = quantity }
	end
end

-- How many of itemName (up to quantity) fit in the inventory
local function getFittingAmount(player: Player, itemName: string, quantity: number): number
	local low, high = 0, quantity
	while low < high do
		local mid = math.ceil((low + high) / 2)
		if InventoryService:CanAddItem(player, itemName, mid) then
			low = mid
		else
			high = mid - 1
		end
	end
	return low
end

-- Gives items to the player; what doesn't fit is dropped in front of them
local function giveOrDrop(player: Player, itemName: string, quantity: number)
	local fitting = getFittingAmount(player, itemName, quantity)
	if fitting > 0 then
		InventoryService:AddItem(player, itemName, fitting)
	end
	if quantity > fitting then
		DroppedItemService:DropItem(player, itemName, quantity - fitting)
	end
end

-- Fuel units the station's fuel slot gives for a tier (0 when its fuel is too weak)
local function getStationFuelUnits(crafting, blueprintId: string, fuelTier: number): number
	local fuel = crafting.Fuels[blueprintId]
	local itemDef = fuel and ItemData.GetItem(fuel.itemName)
	if not (itemDef and itemDef.fuelValue and itemDef.fuelValue >= fuelTier) then return 0 end
	return fuel.quantity * math.floor(itemDef.fuelValue / fuelTier)
end

-- Burns the fuel of `quantity` crafts from the station's fuel slot (checked beforehand)
local function burnStationFuel(crafting, blueprintId: string, recipe, quantity: number)
	for _, input in ipairs(recipe.inputs) do
		if input.fuelTier then
			local fuel = crafting.Fuels[blueprintId]
			local multiplier = math.floor(ItemData.GetItem(fuel.itemName).fuelValue / input.fuelTier)
			fuel.quantity = fuel.quantity - math.ceil(input.quantity * quantity / multiplier)
			if fuel.quantity <= 0 then
				crafting.Fuels[blueprintId] = nil
			end
		end
	end
end

-- Why the station's fuel can't cover `quantity` crafts, nil when it can
local function getMissingFuelReason(crafting, blueprintId: string, recipe, quantity: number): string?
	for _, input in ipairs(recipe.inputs) do
		if input.fuelTier then
			local needed = input.quantity * quantity
			local units = getStationFuelUnits(crafting, blueprintId, input.fuelTier)
			if units < needed then
				return string.format("Not enough Tier %d fuel (need %d, have %d)", input.fuelTier, needed, units)
			end
		end
	end
	return nil
end

-- Whether the station's recipes burn fuel (the Furnace)
local function stationUsesFuel(stationType: string): boolean
	for _, recipe in pairs(Recipes.GetRecipesUsableAt(stationType)) do
		for _, input in ipairs(recipe.inputs) do
			if input.fuelTier then return true end
		end
	end
	return false
end

-- Craft time of the craft's current unit: boosted for the first boostedUnits units
local function getUnitTime(craft, recipe): number
	if craft.doneUnits < (craft.boostedUnits or 0) then
		return Recipes.GetBoostedCraftTime(recipe)
	end
	return recipe.craftTime
end

-- What the client needs to show a station: { craft?, output?, fuel?, charge?, boost? }
local function getStationState(crafting, blueprintId: string)
	local craft = crafting.ActiveCrafts[blueprintId]
	local recipe = craft and Recipes.GetRecipe(craft.recipeId)
	local state = {
		output = crafting.Outputs[blueprintId],
		fuel = crafting.Fuels[blueprintId],
		charge = crafting.Charges[blueprintId],
		boost = crafting.Boosts[blueprintId] == true,
	}
	if craft and recipe then
		state.craft = {
			recipeId = craft.recipeId,
			quantity = craft.quantity,
			doneUnits = craft.doneUnits,
			boostedUnits = craft.boostedUnits,
			unitTime = getUnitTime(craft, recipe),
			unitElapsed = craft.unitStartedAt and os.time() - craft.unitStartedAt or nil,
			paused = craft.unitStartedAt == nil,
		}
	end
	return state
end

-- Moves every unit finished since unitStartedAt into the output slot (offline time included).
-- Pauses the craft when the output slot is full, ends it once every unit is done.
local function advanceCraft(crafting, blueprintId: string)
	local craft = crafting.ActiveCrafts[blueprintId]
	if not craft then return end

	local recipe = Recipes.GetRecipe(craft.recipeId)
	if not recipe then
		crafting.ActiveCrafts[blueprintId] = nil
		return
	end

	local output = recipe.outputs[1]
	local now = os.time()
	while craft.unitStartedAt and craft.doneUnits < craft.quantity and now - craft.unitStartedAt >= getUnitTime(craft, recipe) do
		if not outputHasRoom(crafting, blueprintId, output.itemName, output.quantity) then
			craft.unitStartedAt = nil
			break
		end
		local unitTime = getUnitTime(craft, recipe)
		addToOutput(crafting, blueprintId, output.itemName, output.quantity)
		craft.doneUnits = craft.doneUnits + 1
		craft.unitStartedAt = craft.unitStartedAt + unitTime
	end

	if craft.doneUnits >= craft.quantity then
		crafting.ActiveCrafts[blueprintId] = nil
	end
end

local function cancelTimer(player: Player, blueprintId: string)
	local timers = craftTimers[player]
	if timers and timers[blueprintId] then
		task.cancel(timers[blueprintId])
		timers[blueprintId] = nil
	end
end

-- Advances the station's craft, sends its state to the client and waits for the next unit
local function updateStation(self, player: Player, blueprintId: string)
	cancelTimer(player, blueprintId)

	local crafting = getCraftingData(player)
	if not crafting then return end

	advanceCraft(crafting, blueprintId)
	self.Client.StationStateUpdated:Fire(player, blueprintId, getStationState(crafting, blueprintId))

	local craft = crafting.ActiveCrafts[blueprintId]
	if not (craft and craft.unitStartedAt) then return end

	local recipe = Recipes.GetRecipe(craft.recipeId)
	local waitTime = math.max(0, craft.unitStartedAt + getUnitTime(craft, recipe) - os.time())
	craftTimers[player] = craftTimers[player] or {}
	craftTimers[player][blueprintId] = task.delay(waitTime, function()
		craftTimers[player][blueprintId] = nil
		if player.Parent then
			updateStation(self, player, blueprintId)
		end
	end)
end

-- The station is gone (picked up, broken): give back its output, its fuel slot and the
-- ingredients of the units not crafted yet (fuel already burned is lost)
local function releaseStation(self, player: Player, blueprintId: string)
	cancelTimer(player, blueprintId)

	local crafting = getCraftingData(player)
	if not crafting then return end

	advanceCraft(crafting, blueprintId)
	local craft = crafting.ActiveCrafts[blueprintId]
	local recipe = craft and Recipes.GetRecipe(craft.recipeId)
	if recipe then
		for itemName, amount in pairs(getIngredientNeeds(recipe, craft.quantity - craft.doneUnits)) do
			giveOrDrop(player, itemName, amount)
		end
	end
	crafting.ActiveCrafts[blueprintId] = nil

	local output = crafting.Outputs[blueprintId]
	if output then
		giveOrDrop(player, output.itemName, output.quantity)
		self.ItemCrafted:Fire(player, output.itemName, output.quantity)
		crafting.Outputs[blueprintId] = nil
	end

	local fuel = crafting.Fuels[blueprintId]
	if fuel then
		giveOrDrop(player, fuel.itemName, fuel.quantity)
		crafting.Fuels[blueprintId] = nil
	end

	-- The charge is not an item anymore: it is lost with the station
	crafting.Charges[blueprintId] = nil
	crafting.Boosts[blueprintId] = nil
end

-- Whether the station is high enough tier to hold a charge
local function hasElectricity(player: Player, blueprintId: string): boolean
	return BlueprintService:GetStationTier(player, blueprintId) >= ElectricityConfig.MinStationTier
end

-- Stations that lost their Tier 3 upgrade (removed, station moved) lose their charge and boost
local function clearUnpoweredCharges(self, player: Player)
	local crafting = getCraftingData(player)
	if not crafting then return end

	local stationIds = {}
	for blueprintId in pairs(crafting.Charges) do stationIds[blueprintId] = true end
	for blueprintId in pairs(crafting.Boosts) do stationIds[blueprintId] = true end

	for blueprintId in pairs(stationIds) do
		if BlueprintService:GetBlueprint(player, blueprintId) and not hasElectricity(player, blueprintId) then
			crafting.Charges[blueprintId] = nil
			crafting.Boosts[blueprintId] = nil
			updateStation(self, player, blueprintId)
		end
	end
end

-- Crafts saved in an older format (whole craft delivered at the end, maybe inputs not taken yet)
local function migrateSavedCraft(player: Player, savedCraft)
	local recipe = savedCraft.recipeId and Recipes.GetRecipe(savedCraft.recipeId)
	if not recipe then return nil end

	local quantity = savedCraft.quantity or 1
	if not savedCraft.inputsConsumed then
		if not hasRequiredInputs(player, recipe, quantity, true) or not removeInputs(player, recipe, quantity, true) then
			return nil
		end
	end

	return {
		recipeId = savedCraft.recipeId,
		quantity = quantity,
		doneUnits = 0,
		unitStartedAt = savedCraft.startedAt or os.time(),
	}
end

local function getUsableStation(player: Player, blueprintId: string)
	local blueprint = BlueprintService:GetBlueprint(player, blueprintId)
	if blueprint and blueprint:CanPlayerUse(player.UserId) then
		return blueprint
	end
	return nil
end

--|| Public Functions ||--

-- Called by BlueprintService after LoadPlayerBlueprints: catches up offline time and shows
-- every station's billboard right away, without opening the UI first.
function CraftingService:ResumePlayerCraft(player: Player)
	local crafting = getCraftingData(player)
	if not crafting then return end

	-- Older saves kept a single craft in ActiveCraft
	local legacy = crafting.ActiveCraft
	if legacy and legacy.blueprintId then
		crafting.ActiveCrafts[legacy.blueprintId] = legacy
	end
	crafting.ActiveCraft = {}

	local blueprintIds = {}
	for blueprintId, savedCraft in pairs(crafting.ActiveCrafts) do
		if savedCraft.doneUnits == nil then
			crafting.ActiveCrafts[blueprintId] = migrateSavedCraft(player, savedCraft)
		end
		blueprintIds[blueprintId] = true
	end
	for blueprintId in pairs(crafting.Outputs) do
		blueprintIds[blueprintId] = true
	end
	for blueprintId in pairs(crafting.Fuels) do
		blueprintIds[blueprintId] = true
	end
	for blueprintId in pairs(crafting.Charges) do
		blueprintIds[blueprintId] = true
	end

	for blueprintId in pairs(blueprintIds) do
		if BlueprintService:GetBlueprint(player, blueprintId) then
			updateStation(self, player, blueprintId)
		else
			releaseStation(self, player, blueprintId)
		end
	end
	clearUnpoweredCharges(self, player)
end

function CraftingService:StartSession(player: Player, blueprintId: string)
	if sessions[player] then
		sessions[player] = nil
		self.Client.SessionEnded:Fire(player)
	end

	local blueprint = BlueprintService:GetBlueprint(player, blueprintId)
	if not blueprint then
		return { success = false, reason = "Blueprint not found" }
	end

	if not blueprint:CanPlayerUse(player.UserId) then
		return { success = false, reason = "Cannot use this station" }
	end

	local stationType = blueprint.BlueprintType
	local tier = BlueprintService:GetStationTier(player, blueprintId)
	local recipes = Recipes.GetRecipesUsableAt(stationType, tier)

	sessions[player] = {
		blueprintId = blueprintId,
		stationType = stationType,
	}

	-- Results are never handed over here: the player takes them from the output slot
	updateStation(self, player, blueprintId)

	self.Client.SessionStarted:Fire(player, recipes)
	return { success = true, stationType = stationType, recipes = recipes, tier = tier }
end

function CraftingService:EndSession(player: Player)
	if not sessions[player] then return end
	sessions[player] = nil
	self.Client.SessionEnded:Fire(player)
	-- Station crafts intentionally untouched — they keep running.
end

local function refuseCraft(self, player: Player, reason: string, blueprintId: string?)
	self.Client.CraftFailed:Fire(player, reason, blueprintId)
	return { success = false, reason = reason }
end

-- Ingredients come from the inventory, fuel from the station's fuel slot
function CraftingService:CraftItem(player: Player, recipeId: string, quantity: number?)
	local session = sessions[player]
	if not session then
		return { success = false, reason = "No active crafting session" }
	end

	local now = os.clock()
	if lastCraftTime[player] and (now - lastCraftTime[player]) < CRAFT_COOLDOWN then
		return { success = false, reason = "Crafting too fast" }
	end
	lastCraftTime[player] = now

	local blueprintId = session.blueprintId
	local crafting = getCraftingData(player)
	if not crafting then
		return { success = false, reason = "Cannot access crafting data" }
	end

	-- One craft at a time per station; other stations craft in parallel
	if crafting.ActiveCrafts[blueprintId] then
		return refuseCraft(self, player, "Already crafting", blueprintId)
	end

	local qty = math.clamp(math.floor(quantity or 1), 1, 99)

	local recipe = Recipes.GetRecipe(recipeId)
	if not recipe then
		return { success = false, reason = "Invalid recipe" }
	end

	if not Recipes.CanCraftAt(recipe, session.stationType) then
		return { success = false, reason = "Recipe requires a different station" }
	end

	if not getUsableStation(player, blueprintId) then
		sessions[player] = nil
		self.Client.SessionEnded:Fire(player)
		return { success = false, reason = "Station no longer available" }
	end

	-- Tier checked now, not at session start: the upgrade may have been removed since
	local requiredTier = Recipes.GetRequiredTier(recipe)
	if BlueprintService:GetStationTier(player, blueprintId) < requiredTier then
		return refuseCraft(self, player, string.format("Needs a Tier %d %s", requiredTier, session.stationType), blueprintId)
	end

	-- Backpack recipes stay instant at a station, like in the backpack
	local output = recipe.outputs[1]
	local isInstant = recipe.stationType == "Inventory" or (recipe.craftTime or 0) <= 0

	-- The output slot must be empty or hold the same item (an instant craft needs room for all of it)
	local neededRoom = isInstant and output.quantity * qty or output.quantity
	if not outputHasRoom(crafting, blueprintId, output.itemName, neededRoom) then
		return refuseCraft(self, player, "Take the result out first", blueprintId)
	end

	-- Charge: an electric recipe only crafts the items the charge covers; with the boost switch
	-- ON, the other timed recipes boost the items the charge covers, the rest craft at normal speed.
	-- Before the input and fuel checks: those only need what the charge lets craft
	local charge = crafting.Charges[blueprintId] or 0
	local chargeCost = Recipes.GetChargeCost(recipe)
	local chargedUnits, boostedUnits = 0, 0
	if Recipes.NeedsCharge(recipe) then
		chargedUnits = math.min(qty, math.floor(charge / chargeCost))
		if chargedUnits <= 0 then
			return refuseCraft(self, player, string.format("Needs %d%% charge", chargeCost), blueprintId)
		end
		qty = chargedUnits
	elseif crafting.Boosts[blueprintId] and not isInstant and hasElectricity(player, blueprintId) then
		boostedUnits = math.min(qty, math.floor(charge / chargeCost))
		chargedUnits = boostedUnits
	end

	local hasInputs, missingReason = hasRequiredInputs(player, recipe, qty)
	if not hasInputs then
		return refuseCraft(self, player, missingReason, blueprintId)
	end

	local missingFuelReason = getMissingFuelReason(crafting, blueprintId, recipe, qty)
	if missingFuelReason then
		return refuseCraft(self, player, missingFuelReason, blueprintId)
	end

	-- Take the inputs now: they can't be used elsewhere while the craft runs
	if not removeInputs(player, recipe, qty) then
		return refuseCraft(self, player, "Failed to consume materials", blueprintId)
	end
	burnStationFuel(crafting, blueprintId, recipe, qty)
	if chargedUnits > 0 then
		local chargeLeft = charge - chargedUnits * chargeCost
		crafting.Charges[blueprintId] = chargeLeft > 0 and chargeLeft or nil
	end

	if isInstant then
		addToOutput(crafting, blueprintId, output.itemName, output.quantity * qty)
	else
		crafting.ActiveCrafts[blueprintId] = {
			recipeId = recipeId,
			quantity = qty,
			doneUnits = 0,
			boostedUnits = boostedUnits > 0 and boostedUnits or nil,
			unitStartedAt = os.time(),
		}
	end

	updateStation(self, player, blueprintId)
	return { success = true }
end

-- Moves the station's output into the inventory (as much as fits)
function CraftingService:CollectOutput(player: Player, blueprintId: string)
	if not getUsableStation(player, blueprintId) then
		return { success = false, reason = "Station not available" }
	end

	local crafting = getCraftingData(player)
	local output = crafting and crafting.Outputs[blueprintId]
	if not output then
		return { success = false, reason = "Nothing to collect" }
	end

	local amount = getFittingAmount(player, output.itemName, output.quantity)
	if amount <= 0 or not InventoryService:AddItem(player, output.itemName, amount) then
		return refuseCraft(self, player, "Inventory full", blueprintId)
	end

	output.quantity = output.quantity - amount
	if output.quantity <= 0 then
		crafting.Outputs[blueprintId] = nil
	end
	self.ItemCrafted:Fire(player, output.itemName, amount)

	-- A craft paused on a full output slot goes on: its finished unit comes out first
	local craft = crafting.ActiveCrafts[blueprintId]
	if craft and not craft.unitStartedAt then
		local recipe = Recipes.GetRecipe(craft.recipeId)
		craft.unitStartedAt = os.time() - (recipe and getUnitTime(craft, recipe) or 0)
	end

	updateStation(self, player, blueprintId)
	return { success = true, collected = amount }
end

-- Stops the station's craft: finished units stay in the output slot, the ingredients of the
-- others come back (the fuel is burned, the charge is used)
function CraftingService:CancelCraft(player: Player, blueprintId: string)
	if not getUsableStation(player, blueprintId) then
		return { success = false, reason = "Station not available" }
	end

	local crafting = getCraftingData(player)
	if not (crafting and crafting.ActiveCrafts[blueprintId]) then
		return { success = false, reason = "Nothing to cancel" }
	end

	cancelTimer(player, blueprintId)
	advanceCraft(crafting, blueprintId)

	local craft = crafting.ActiveCrafts[blueprintId]
	local recipe = craft and Recipes.GetRecipe(craft.recipeId)
	if recipe then
		for itemName, amount in pairs(getIngredientNeeds(recipe, craft.quantity - craft.doneUnits)) do
			giveOrDrop(player, itemName, amount)
		end
	end
	crafting.ActiveCrafts[blueprintId] = nil

	updateStation(self, player, blueprintId)
	return { success = true }
end

-- Puts up to `quantity` of a fuel item from the inventory into the station's fuel slot (one
-- stack). A different fuel already there goes back to the inventory first (one fuel type).
function CraftingService:AddFuel(player: Player, blueprintId: string, itemName: string, quantity: number)
	if type(blueprintId) ~= "string" or type(itemName) ~= "string" or type(quantity) ~= "number" then
		return { success = false, reason = "Invalid request" }
	end

	local blueprint = getUsableStation(player, blueprintId)
	if not blueprint or not stationUsesFuel(blueprint.BlueprintType) then
		return { success = false, reason = "Station not available" }
	end

	local itemDef = ItemData.GetItem(itemName)
	if not (itemDef and itemDef.fuelValue) then
		return refuseCraft(self, player, "This item is not a fuel", blueprintId)
	end

	local crafting = getCraftingData(player)
	local inventory = InventoryService:GetInventory(player)
	if not (crafting and inventory) then
		return { success = false, reason = "Cannot access data" }
	end

	local fuel = crafting.Fuels[blueprintId]
	local inSlot = fuel and fuel.itemName == itemName and fuel.quantity or 0
	local owned, sources = findItemsByName(inventory, itemName)
	local amount = math.min(math.floor(quantity), owned, getMaxStack(itemName) - inSlot)
	if amount <= 0 then
		return refuseCraft(self, player, owned <= 0 and "Missing " .. itemName or "Fuel slot full", blueprintId)
	end

	if fuel and fuel.itemName ~= itemName then
		giveOrDrop(player, fuel.itemName, fuel.quantity)
	end

	local remaining = amount
	for _, source in ipairs(sources) do
		if remaining <= 0 then break end
		local toRemove = math.min(remaining, source.quantity)
		InventoryService:RemoveItem(player, source.id, toRemove)
		remaining = remaining - toRemove
	end

	crafting.Fuels[blueprintId] = { itemName = itemName, quantity = inSlot + amount }
	updateStation(self, player, blueprintId)
	return { success = true, added = amount }
end

-- Takes the station's fuel back into the inventory (as much as fits)
function CraftingService:RemoveFuel(player: Player, blueprintId: string)
	if not getUsableStation(player, blueprintId) then
		return { success = false, reason = "Station not available" }
	end

	local crafting = getCraftingData(player)
	local fuel = crafting and crafting.Fuels[blueprintId]
	if not fuel then
		return { success = false, reason = "No fuel" }
	end

	local amount = getFittingAmount(player, fuel.itemName, fuel.quantity)
	if amount <= 0 or not InventoryService:AddItem(player, fuel.itemName, amount) then
		return refuseCraft(self, player, "Inventory full", blueprintId)
	end

	fuel.quantity = fuel.quantity - amount
	if fuel.quantity <= 0 then
		crafting.Fuels[blueprintId] = nil
	end

	updateStation(self, player, blueprintId)
	return { success = true, removed = amount }
end

-- Puts Electricity items from the inventory into a Tier 3+ station: each one adds
-- ElectricityConfig.ChargePerItem % of charge, only as many as fit under MaxCharge
function CraftingService:AddCharge(player: Player, blueprintId: string, quantity: number)
	if type(blueprintId) ~= "string" or type(quantity) ~= "number" then
		return { success = false, reason = "Invalid request" }
	end

	if not getUsableStation(player, blueprintId) then
		return { success = false, reason = "Station not available" }
	end
	if not hasElectricity(player, blueprintId) then
		return refuseCraft(self, player, string.format("Needs a Tier %d station", ElectricityConfig.MinStationTier), blueprintId)
	end

	local crafting = getCraftingData(player)
	local inventory = InventoryService:GetInventory(player)
	if not (crafting and inventory) then
		return { success = false, reason = "Cannot access data" }
	end

	local charge = crafting.Charges[blueprintId] or 0
	local itemName = ElectricityConfig.ItemName
	local owned, sources = findItemsByName(inventory, itemName)
	local room = math.floor((ElectricityConfig.MaxCharge - charge) / ElectricityConfig.ChargePerItem)
	local amount = math.min(math.floor(quantity), owned, room)
	if amount <= 0 then
		return refuseCraft(self, player, owned <= 0 and "Missing " .. itemName or "Charge full", blueprintId)
	end

	local remaining = amount
	for _, source in ipairs(sources) do
		if remaining <= 0 then break end
		local toRemove = math.min(remaining, source.quantity)
		InventoryService:RemoveItem(player, source.id, toRemove)
		remaining = remaining - toRemove
	end

	crafting.Charges[blueprintId] = charge + amount * ElectricityConfig.ChargePerItem
	updateStation(self, player, blueprintId)
	return { success = true, added = amount }
end

-- The station's boost switch: ON boosts the next crafts of non-electric recipes (paid with charge)
function CraftingService:SetBoost(player: Player, blueprintId: string, enabled: boolean)
	if type(blueprintId) ~= "string" or type(enabled) ~= "boolean" then
		return { success = false, reason = "Invalid request" }
	end

	if not getUsableStation(player, blueprintId) then
		return { success = false, reason = "Station not available" }
	end
	if not hasElectricity(player, blueprintId) then
		return refuseCraft(self, player, string.format("Needs a Tier %d station", ElectricityConfig.MinStationTier), blueprintId)
	end

	local crafting = getCraftingData(player)
	if not crafting then
		return { success = false, reason = "Cannot access crafting data" }
	end

	crafting.Boosts[blueprintId] = enabled or nil
	updateStation(self, player, blueprintId)
	return { success = true, boost = enabled }
end

function CraftingService:GetSession(player: Player)
	return sessions[player]
end

function CraftingService:CraftInventoryItem(player: Player, recipeId: string, quantity: number?)
	local qty = quantity or 1
	qty = math.clamp(qty, 1, 99)

	local recipe = Recipes.GetRecipe(recipeId)
	if not recipe then
		return { success = false, reason = "Recipe not found" }
	end

	if recipe.stationType ~= "Inventory" then
		return { success = false, reason = "Not an inventory recipe" }
	end

	-- Cooldown check
	local now = os.clock()
	if lastCraftTime[player] and (now - lastCraftTime[player]) < CRAFT_COOLDOWN then
		return { success = false, reason = "Crafting too fast" }
	end
	lastCraftTime[player] = now

	-- Check inputs
	local hasInputs, reason = hasRequiredInputs(player, recipe, qty)
	if not hasInputs then
		return { success = false, reason = reason }
	end

	-- Inventory crafting is always instant (no station required)
	local removed = removeInputs(player, recipe, qty)
	if not removed then
		return { success = false, reason = "Failed to consume inputs" }
	end

	local added = addOutputs(player, recipe, qty)
	if not added then
		-- Failed to add outputs, should refund inputs but for now just fail
		return { success = false, reason = "Inventory full" }
	end

	return { success = true }
end

--|| Client Methods ||--

function CraftingService.Client:StartSession(player: Player, blueprintId: string)
	return self.Server:StartSession(player, blueprintId)
end

function CraftingService.Client:EndSession(player: Player)
	return self.Server:EndSession(player)
end

function CraftingService.Client:CraftItem(player: Player, recipeId: string, quantity: number?)
	return self.Server:CraftItem(player, recipeId, quantity)
end

function CraftingService.Client:AddFuel(player: Player, blueprintId: string, itemName: string, quantity: number)
	return self.Server:AddFuel(player, blueprintId, itemName, quantity)
end

function CraftingService.Client:RemoveFuel(player: Player, blueprintId: string)
	return self.Server:RemoveFuel(player, blueprintId)
end

function CraftingService.Client:AddCharge(player: Player, blueprintId: string, quantity: number)
	return self.Server:AddCharge(player, blueprintId, quantity)
end

function CraftingService.Client:SetBoost(player: Player, blueprintId: string, enabled: boolean)
	return self.Server:SetBoost(player, blueprintId, enabled)
end

function CraftingService.Client:CollectOutput(player: Player, blueprintId: string)
	return self.Server:CollectOutput(player, blueprintId)
end

function CraftingService.Client:CancelCraft(player: Player, blueprintId: string)
	return self.Server:CancelCraft(player, blueprintId)
end

function CraftingService.Client:CraftInventoryItem(player: Player, recipeId: string, quantity: number?)
	return self.Server:CraftInventoryItem(player, recipeId, quantity)
end

--|| Lifecycle ||--

function CraftingService:KnitStart()
	BlueprintService = Knit.GetService("BlueprintService")
	InventoryService = Knit.GetService("InventoryService")
	DataService = Knit.GetService("DataService")
	DroppedItemService = Knit.GetService("DroppedItemService")

	-- A station picked up or broken gives back its output, fuel and unused ingredients (its charge
	-- is lost). Any change can also remove a Tier 3 upgrade: those stations lose their charge.
	BlueprintService.BlueprintChanged:Connect(function(player, blueprintId)
		local crafting = getCraftingData(player)
		if not crafting then return end

		if not BlueprintService:GetBlueprint(player, blueprintId)
			and (crafting.ActiveCrafts[blueprintId] or crafting.Outputs[blueprintId] or crafting.Fuels[blueprintId]
				or crafting.Charges[blueprintId] or crafting.Boosts[blueprintId])
		then
			releaseStation(self, player, blueprintId)
		end
		clearUnpoweredCharges(self, player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil

		for _, thread in pairs(craftTimers[player] or {}) do
			task.cancel(thread)
		end
		craftTimers[player] = nil

		lastCraftTime[player] = nil
	end)
end

return CraftingService
