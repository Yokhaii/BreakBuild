--[=[
	PassiveBlueprintService
	Completed blueprints whose definition has a `passive` table (BirdNest...) produce
	loot on their own: one roll from `passive.loot` every `passive.interval` seconds.

	- Loot waits in playerData.PassiveBlueprints[blueprintType].Stored (one entry per trip,
	  up to passive.maxStored) until the owner clicks the structure to collect it.
	- The timer lives on the placed blueprint (bpData.passiveLastRollAt, os.time()), so
	  offline time counts on rejoin, but time spent picked up does not.
	- While storage is full the timer is paused.

	Fuel passives (`passive.fuel`, the Driller) only produce while they burn fuel:
	- The owner holds the fuel item and clicks the completed structure (AddFuel), one per click.
	  Each one adds fuel.secondsPerItem of production, up to fuel.maxItems.
	- Fuel left (seconds) is kept in playerData.PassiveBlueprints[blueprintType].FuelSeconds,
	  with the loot. The current find's progress lives on the placed blueprint
	  (bpData.passiveProgress seconds, bpData.passiveUpdatedAt os.time()).
	- No fuel or storage full: paused, no fuel burned. Offline time counts, up to the fuel left.

	Picked up: once no structure of that type is placed anymore (hammer, broken), the stored
	loot and every fuel item not started yet go back to the inventory (dropped in front of the
	player if full), so a passive structure is always empty when placed again. Also checked on
	join, for loot left by older saves.
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Knit = require(ReplicatedStorage.Packages.Knit)
local BlueprintDefinitions = require(ReplicatedStorage.Shared.Data.Blueprints)
local ItemData = require(ReplicatedStorage.Shared.Data.Items)

local DataService
local InventoryService
local BlueprintService
local DroppedItemService

local PassiveBlueprintService = Knit.CreateService({
	Name = "PassiveBlueprintService",
	Client = {
		StateUpdated = Knit.CreateSignal(), -- (blueprintId, state)
		ItemsReturned = Knit.CreateSignal(), -- (blueprintId, items, wasOffline, blueprintType)
	},
})

local TICK_INTERVAL = 1

--|| Private Helpers ||--

local function getStorage(player: Player, blueprintType: string)
	local data = DataService:GetData(player)
	if not data then return nil end
	if not data.PassiveBlueprints then
		data.PassiveBlueprints = {}
	end
	if not data.PassiveBlueprints[blueprintType] then
		data.PassiveBlueprints[blueprintType] = { Stored = {} }
	end
	return data.PassiveBlueprints[blueprintType]
end

local function getPlacedBlueprintData(player: Player, blueprintId: string)
	local data = DataService:GetData(player)
	if not data or not data.Blueprints then return nil end
	for _, bpData in ipairs(data.Blueprints.PlacedBlueprints) do
		if bpData.id == blueprintId then
			return bpData
		end
	end
	return nil
end

-- Only placed, completed blueprints with a passive definition that are loaded in the world produce
local function getActivePassive(player: Player, bpData)
	local definition = BlueprintDefinitions.GetDefinition(bpData.blueprintType)
	if not definition or not definition.passive then return nil end
	if not bpData.completedAt or bpData.completedAt <= 0 then return nil end
	if not BlueprintService:GetBlueprint(player, bpData.id) then return nil end
	return definition.passive
end

local function rollLoot(lootTable)
	local totalWeight = 0
	for _, entry in ipairs(lootTable) do
		totalWeight = totalWeight + entry.weight
	end

	local roll = math.random() * totalWeight
	for _, entry in ipairs(lootTable) do
		roll = roll - entry.weight
		if roll <= 0 then
			return {
				itemName = entry.itemName,
				quantity = math.random(entry.min or 1, entry.max or 1),
			}
		end
	end

	local last = lootTable[#lootTable]
	return { itemName = last.itemName, quantity = last.min or 1 }
end

local function buildState(passive, storage, bpData, now: number)
	local stored = #storage.Stored
	local isFull = stored >= passive.maxStored

	local fuel = passive.fuel
	if fuel then
		local fuelSeconds = storage.FuelSeconds or 0
		return {
			stored = stored,
			maxStored = passive.maxStored,
			interval = passive.interval,
			secsRemaining = not isFull and math.max(0, passive.interval - (bpData.passiveProgress or 0)) or nil,
			isRunning = not isFull and fuelSeconds > 0,
			fuel = {
				itemName = fuel.itemName,
				quantity = math.ceil(fuelSeconds / fuel.secondsPerItem),
				maxQuantity = fuel.maxItems,
				secondsLeft = fuelSeconds,
			},
		}
	end

	local lastRollAt = bpData.passiveLastRollAt or bpData.completedAt
	return {
		stored = stored,
		maxStored = passive.maxStored,
		interval = passive.interval,
		secsRemaining = not isFull and math.max(0, lastRollAt + passive.interval - now) or nil,
	}
end

-- Roll every trip finished since the last roll. Returns the new loot entries
local function produce(passive, storage, bpData, now: number)
	local lastRollAt = bpData.passiveLastRollAt or bpData.completedAt
	local room = passive.maxStored - #storage.Stored

	if room <= 0 then
		-- Full: the bird waits, the next trip starts once the nest is emptied
		bpData.passiveLastRollAt = now
		return {}
	end

	local trips = math.floor((now - lastRollAt) / passive.interval)
	if trips <= 0 then
		bpData.passiveLastRollAt = lastRollAt
		return {}
	end

	local newItems = {}
	for _ = 1, math.min(trips, room) do
		local loot = rollLoot(passive.loot)
		table.insert(storage.Stored, loot)
		table.insert(newItems, loot)
	end

	if trips >= room then
		bpData.passiveLastRollAt = now
	else
		bpData.passiveLastRollAt = lastRollAt + trips * passive.interval
	end

	return newItems
end

-- Fuel passives: produce for the time elapsed since the last update, as long as there is
-- fuel and room. Returns the new loot entries
local function produceWithFuel(passive, storage, bpData, now: number)
	local elapsed = math.max(0, now - (bpData.passiveUpdatedAt or now))
	bpData.passiveUpdatedAt = now

	local progress = bpData.passiveProgress or 0
	local room = passive.maxStored - #storage.Stored
	local fuelSeconds = storage.FuelSeconds or 0
	if elapsed <= 0 or room <= 0 or fuelSeconds <= 0 then
		return {}
	end

	-- Run until the time, the fuel or the room runs out
	local secondsToFill = room * passive.interval - progress
	local runTime = math.min(elapsed, fuelSeconds, secondsToFill)
	storage.FuelSeconds = fuelSeconds - runTime
	progress = progress + runTime

	local newItems = {}
	local finds = math.floor(progress / passive.interval)
	for _ = 1, finds do
		local loot = rollLoot(passive.loot)
		table.insert(storage.Stored, loot)
		table.insert(newItems, loot)
	end
	bpData.passiveProgress = progress - finds * passive.interval

	return newItems
end

local function isRunning(passive, storage): boolean
	return #storage.Stored < passive.maxStored and (storage.FuelSeconds or 0) > 0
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

local function hasPlacedBlueprintOfType(player: Player, blueprintType: string): boolean
	local data = DataService:GetData(player)
	if not data or not data.Blueprints then return false end
	for _, bpData in ipairs(data.Blueprints.PlacedBlueprints) do
		if bpData.blueprintType == blueprintType then
			return true
		end
	end
	return false
end

-- Passives with no structure placed: give back the stored loot and the fuel items
-- not started yet (the one burning is lost, like fuel burned in the Furnace)
local function emptyPickedUpPassives(player: Player)
	local data = DataService:GetData(player)
	if not data or not data.PassiveBlueprints then return end

	for blueprintType, storage in pairs(data.PassiveBlueprints) do
		local definition = BlueprintDefinitions.GetDefinition(blueprintType)
		local passive = definition and definition.passive
		if not passive then continue end
		if hasPlacedBlueprintOfType(player, blueprintType) then continue end

		for _, loot in ipairs(storage.Stored) do
			giveOrDrop(player, loot.itemName, loot.quantity)
		end
		storage.Stored = {}

		local fuel = passive.fuel
		if fuel and (storage.FuelSeconds or 0) > 0 then
			local fuelItems = math.floor(storage.FuelSeconds / fuel.secondsPerItem)
			if fuelItems > 0 then
				giveOrDrop(player, fuel.itemName, fuelItems)
			end
			storage.FuelSeconds = 0
		end
	end
end

--|| Public Functions ||--

-- Called once the player's blueprints are loaded: loot kept by a structure picked up
-- before it was emptied on pickup goes back to the inventory
function PassiveBlueprintService:EmptyPickedUpPassives(player: Player)
	emptyPickedUpPassives(player)
end

function PassiveBlueprintService:GetState(player: Player, blueprintId: string)
	local bpData = getPlacedBlueprintData(player, blueprintId)
	if not bpData then return nil end

	local passive = getActivePassive(player, bpData)
	if not passive then return nil end

	local storage = getStorage(player, bpData.blueprintType)
	if not storage then return nil end

	return buildState(passive, storage, bpData, os.time())
end

-- Give the stored loot to the player. Stops at the first item that does not fit
-- Returns: collectedCount, remainingCount
function PassiveBlueprintService:Collect(player: Player, blueprintId: string)
	local bpData = getPlacedBlueprintData(player, blueprintId)
	if not bpData or bpData.ownerId ~= player.UserId then return 0, 0 end

	local passive = getActivePassive(player, bpData)
	if not passive then return 0, 0 end

	local storage = getStorage(player, bpData.blueprintType)
	if not storage then return 0, 0 end

	local wasFull = #storage.Stored >= passive.maxStored
	local collected = 0
	while #storage.Stored > 0 do
		local loot = storage.Stored[1]
		if not InventoryService:AddItem(player, loot.itemName, loot.quantity) then
			break
		end
		table.remove(storage.Stored, 1)
		collected = collected + 1
	end

	local now = os.time()
	if wasFull and collected > 0 and not passive.fuel then
		-- The bird leaves again now that there is room
		bpData.passiveLastRollAt = now
	end

	self.Client.StateUpdated:Fire(player, blueprintId, buildState(passive, storage, bpData, now))
	return collected, #storage.Stored
end

-- Put ONE of the equipped fuel item into a fuel passive (Driller)
-- Returns: success, errorMessage?
function PassiveBlueprintService:AddFuel(player: Player, blueprintId: string)
	local bpData = getPlacedBlueprintData(player, blueprintId)
	if not bpData or bpData.ownerId ~= player.UserId then return false, "Structure not found" end

	local passive = getActivePassive(player, bpData)
	local fuel = passive and passive.fuel
	if not fuel then return false, "This structure doesn't need fuel" end

	local definition = BlueprintDefinitions.GetDefinition(bpData.blueprintType)
	local structureName = definition.displayName or definition.name
	local fuelConfig = ItemData.GetItem(fuel.itemName)
	local fuelName = fuelConfig and fuelConfig.displayName or fuel.itemName

	local inventory = InventoryService:GetInventory(player)
	local equippedItem = inventory and inventory.EquippedSlot and inventory.Hotbar[inventory.EquippedSlot]
	if not equippedItem or equippedItem.itemName ~= fuel.itemName then
		return false, string.format("Hold %s to fuel the %s", fuelName, structureName)
	end

	local storage = getStorage(player, bpData.blueprintType)
	if not storage then return false, "Data not loaded" end

	-- Count what was produced so far before the new fuel burns
	local now = os.time()
	local newItems = produceWithFuel(passive, storage, bpData, now)
	if #newItems > 0 then
		self.Client.ItemsReturned:Fire(player, blueprintId, newItems, false, bpData.blueprintType)
	end

	if (storage.FuelSeconds or 0) + fuel.secondsPerItem > fuel.maxItems * fuel.secondsPerItem then
		self.Client.StateUpdated:Fire(player, blueprintId, buildState(passive, storage, bpData, now))
		return false, string.format("The %s is full of %s", structureName, fuelName)
	end

	if not InventoryService:RemoveItem(player, equippedItem.id, 1) then
		return false, "Failed to use " .. fuelName
	end
	storage.FuelSeconds = (storage.FuelSeconds or 0) + fuel.secondsPerItem

	self.Client.StateUpdated:Fire(player, blueprintId, buildState(passive, storage, bpData, now))
	return true
end

--|| Client Functions ||--

function PassiveBlueprintService.Client:GetState(player: Player, blueprintId: string)
	return self.Server:GetState(player, blueprintId)
end

function PassiveBlueprintService.Client:Collect(player: Player, blueprintId: string)
	return self.Server:Collect(player, blueprintId)
end

function PassiveBlueprintService.Client:AddFuel(player: Player, blueprintId: string)
	return self.Server:AddFuel(player, blueprintId)
end

--|| KnitStart ||--

function PassiveBlueprintService:KnitStart()
	DataService = Knit.GetService("DataService")
	InventoryService = Knit.GetService("InventoryService")
	BlueprintService = Knit.GetService("BlueprintService")
	DroppedItemService = Knit.GetService("DroppedItemService")

	-- Catch typos in loot tables early
	for blueprintType, definition in pairs(BlueprintDefinitions.GetAllDefinitions()) do
		if definition.passive then
			for _, entry in ipairs(definition.passive.loot) do
				if not ItemData.IsValidItem(entry.itemName) then
					warn("[PassiveBlueprintService] Unknown loot item in", blueprintType, ":", entry.itemName)
				end
			end
		end
	end

	-- A nest that just got completed or placed shows its timer right away
	BlueprintService.BlueprintChanged:Connect(function(player, blueprintId)
		if not BlueprintService:GetBlueprint(player, blueprintId) then
			-- Removed (hammer, broken): it gives back what it holds
			emptyPickedUpPassives(player)
			return
		end

		local state = self:GetState(player, blueprintId)
		if state then
			self.Client.StateUpdated:Fire(player, blueprintId, state)
		end
	end)

	-- Players whose first tick already ran: everything rolled on the first tick
	-- was produced while they were offline
	local tickedPlayers = {}

	task.spawn(function()
		while true do
			task.wait(TICK_INTERVAL)
			local now = os.time()

			for _, player in ipairs(Players:GetPlayers()) do
				-- Read the profile directly: GetData yields until the data is loaded
				local profile = DataService.Profiles[player]
				local data = profile and profile.Data
				if not data or not data.Blueprints then continue end

				local hasLoadedPassive = false
				for _, bpData in ipairs(data.Blueprints.PlacedBlueprints) do
					local passive = getActivePassive(player, bpData)
					if not passive then continue end
					hasLoadedPassive = true

					local storage = getStorage(player, bpData.blueprintType)
					local wasRunning = passive.fuel and isRunning(passive, storage)
					local newItems = if passive.fuel
						then produceWithFuel(passive, storage, bpData, now)
						else produce(passive, storage, bpData, now)
					-- Fuel passives also update when they start or stop (fuel ran out, storage full)
					local runningChanged = passive.fuel and wasRunning ~= isRunning(passive, storage)
					if #newItems > 0 or runningChanged then
						if #newItems > 0 then
							self.Client.ItemsReturned:Fire(player, bpData.id, newItems, not tickedPlayers[player], bpData.blueprintType)
						end
						self.Client.StateUpdated:Fire(player, bpData.id, buildState(passive, storage, bpData, now))
					end
				end

				if hasLoadedPassive then
					tickedPlayers[player] = true
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		tickedPlayers[player] = nil
	end)
end

return PassiveBlueprintService
