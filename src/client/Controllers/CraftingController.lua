local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Knit = require(ReplicatedStorage.Packages.Knit)

local Store = require(StarterPlayer.StarterPlayerScripts.Client.Rodux.Store)
local Actions = StarterPlayer.StarterPlayerScripts.Client.Rodux.Actions
local CraftingActions = require(Actions.CraftingActions)

local CraftingController = Knit.CreateController({
	Name = "CraftingController",
})

local CraftingService
local currentBlueprintId = nil
-- A craft request waiting for the server (a second click is ignored meanwhile)
local craftPending = false

-- The pool's items were sent with the craft: the pool is emptied once the server answered,
-- so the inventory shown (server inventory minus the pool) never shows them back in between
local function clearPoolAfterCraft()
	craftPending = false
	local CraftingPoolActions = require(Actions.CraftingPoolActions)
	Store:dispatch(CraftingPoolActions.clearCraftingPool())
end

function CraftingController:StartSession(blueprintId: string)
	currentBlueprintId = blueprintId

	-- Clear crafting pool when starting a new session (switching between crafting systems)
	local CraftingPoolActions = require(Actions.CraftingPoolActions)
	local InventoryActions = require(Actions.InventoryActions)
	local poolState = Store:getState().CraftingPoolReducer

	if poolState and poolState.Pool and #poolState.Pool > 0 then
		-- Restore all pool items to inventory first
		local inventoryState = Store:getState().InventoryReducer
		local slotTotals = {}

		for _, entry in ipairs(poolState.Pool) do
			if entry.gridIndex and entry.itemId then
				if not slotTotals[entry.gridIndex] then
					slotTotals[entry.gridIndex] = { itemId = entry.itemId, itemName = entry.itemName, totalQuantity = 0 }
				end
				slotTotals[entry.gridIndex].totalQuantity = slotTotals[entry.gridIndex].totalQuantity + entry.quantity
			end
		end

		for gridIndex, data in pairs(slotTotals) do
			local currentSlot = nil
			if gridIndex <= 21 then
				currentSlot = inventoryState.Backpack[gridIndex]
			else
				currentSlot = inventoryState.Hotbar[gridIndex - 21]
			end

			if currentSlot and currentSlot.itemName == data.itemName then
				Store:dispatch(InventoryActions.restoreGridSlot(gridIndex, {
					id = currentSlot.id,
					itemName = data.itemName,
					quantity = currentSlot.quantity + data.totalQuantity,
				}))
			else
				Store:dispatch(InventoryActions.restoreGridSlot(gridIndex, {
					id = data.itemId,
					itemName = data.itemName,
					quantity = data.totalQuantity,
				}))
			end
		end

		Store:dispatch(CraftingPoolActions.clearCraftingPool())
	end

	CraftingService:StartSession(blueprintId)
		:andThen(function(result)
			if result.success then
				Store:dispatch(CraftingActions.setSession({
					blueprintId = blueprintId,
					stationType = result.stationType,
					recipes = result.recipes,
					tier = result.tier,
				}))
			else
				warn("[CraftingController] StartSession failed:", result.reason)
				currentBlueprintId = nil
			end
		end)
		:catch(function(err)
			warn("[CraftingController] StartSession error:", err)
			currentBlueprintId = nil
		end)
end

function CraftingController:EndSession()
	if not currentBlueprintId then return end

	-- Clear crafting pool when ending session (restore items to inventory)
	local CraftingPoolActions = require(Actions.CraftingPoolActions)
	local InventoryActions = require(Actions.InventoryActions)
	local poolState = Store:getState().CraftingPoolReducer

	if poolState and poolState.Pool and #poolState.Pool > 0 then
		-- Restore all pool items to inventory
		local inventoryState = Store:getState().InventoryReducer
		local slotTotals = {}

		for _, entry in ipairs(poolState.Pool) do
			if entry.gridIndex and entry.itemId then
				if not slotTotals[entry.gridIndex] then
					slotTotals[entry.gridIndex] = { itemId = entry.itemId, itemName = entry.itemName, totalQuantity = 0 }
				end
				slotTotals[entry.gridIndex].totalQuantity = slotTotals[entry.gridIndex].totalQuantity + entry.quantity
			end
		end

		for gridIndex, data in pairs(slotTotals) do
			local currentSlot = nil
			if gridIndex <= 21 then
				currentSlot = inventoryState.Backpack[gridIndex]
			else
				currentSlot = inventoryState.Hotbar[gridIndex - 21]
			end

			if currentSlot and currentSlot.itemName == data.itemName then
				Store:dispatch(InventoryActions.restoreGridSlot(gridIndex, {
					id = currentSlot.id,
					itemName = data.itemName,
					quantity = currentSlot.quantity + data.totalQuantity,
				}))
			else
				Store:dispatch(InventoryActions.restoreGridSlot(gridIndex, {
					id = data.itemId,
					itemName = data.itemName,
					quantity = data.totalQuantity,
				}))
			end
		end

		Store:dispatch(CraftingPoolActions.clearCraftingPool())
	end

	CraftingService:EndSession()
		:catch(function(err)
			warn("[CraftingController] EndSession error:", err)
		end)

	currentBlueprintId = nil
	Store:dispatch(CraftingActions.clearSession())
end

-- Ingredients come from the inventory, the Furnace's fuel from its fuel slot
function CraftingController:CraftItem(recipeId: string, quantity: number?)
	if not currentBlueprintId or craftPending then return end
	craftPending = true

	CraftingService:CraftItem(recipeId, quantity or 1)
		:andThen(function(result)
			clearPoolAfterCraft()
			if not result.success and not result.crafting then
				warn("[CraftingController] CraftItem failed:", result.reason)
			end
		end)
		:catch(function(err)
			clearPoolAfterCraft()
			warn("[CraftingController] CraftItem error:", err)
		end)
end

-- Take a station's results from its output slot into the inventory
function CraftingController:CollectOutput(blueprintId: string)
	CraftingService:CollectOutput(blueprintId)
		:catch(function(err)
			warn("[CraftingController] CollectOutput error:", err)
		end)
end

-- Stop a station's craft: unused ingredients come back, finished results stay in the output slot
function CraftingController:CancelCraft(blueprintId: string)
	CraftingService:CancelCraft(blueprintId)
		:andThen(function(result)
			if not result.success then
				warn("[CraftingController] CancelCraft failed:", result.reason)
			end
		end)
		:catch(function(err)
			warn("[CraftingController] CancelCraft error:", err)
		end)
end

-- Puts fuel from the inventory into the open station's fuel slot (a different fuel there comes back)
function CraftingController:AddFuel(itemName: string, quantity: number)
	if not currentBlueprintId then return end

	CraftingService:AddFuel(currentBlueprintId, itemName, quantity)
		:catch(function(err)
			warn("[CraftingController] AddFuel error:", err)
		end)
end

-- Takes the open station's fuel back into the inventory
function CraftingController:RemoveFuel()
	if not currentBlueprintId then return end

	CraftingService:RemoveFuel(currentBlueprintId)
		:catch(function(err)
			warn("[CraftingController] RemoveFuel error:", err)
		end)
end

-- Puts Electricity from the inventory into the open station's charge (Tier 3+)
function CraftingController:AddCharge(quantity: number)
	if not currentBlueprintId then return end

	CraftingService:AddCharge(currentBlueprintId, quantity)
		:catch(function(err)
			warn("[CraftingController] AddCharge error:", err)
		end)
end

-- Flicks the open station's boost switch
function CraftingController:SetBoost(enabled: boolean)
	if not currentBlueprintId then return end

	CraftingService:SetBoost(currentBlueprintId, enabled)
		:catch(function(err)
			warn("[CraftingController] SetBoost error:", err)
		end)
end

-- Craft directly from inventory (no session required)
function CraftingController:CraftInventoryItem(recipeId: string, quantity: number?)
	if craftPending then return end
	craftPending = true

	CraftingService:CraftInventoryItem(recipeId, quantity or 1)
		:andThen(function(result)
			clearPoolAfterCraft()
			if not result.success and not result.crafting then
				warn("[CraftingController] CraftInventoryItem failed:", result.reason)
			end
		end)
		:catch(function(err)
			clearPoolAfterCraft()
			warn("[CraftingController] CraftInventoryItem error:", err)
		end)
end

function CraftingController:HasActiveSession(): boolean
	return currentBlueprintId ~= nil
end

function CraftingController:KnitStart()
	CraftingService = Knit.GetService("CraftingService")
end

return CraftingController
