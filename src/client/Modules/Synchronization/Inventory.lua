--[=[
	Inventory Synchronization Module
	Connects InventoryService signals to Rodux store.
	The crafting pool (CraftingPoolReducer) holds items the server still has in the inventory,
	so the inventory shown is always the last server inventory minus the pool: an item put back
	from the pool reappears, and a server update while the pool is full doesn't duplicate it.
]=]

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

-- Modules
local Knit = require(ReplicatedStorage.Packages.Knit)
local Store = require(StarterPlayer.StarterPlayerScripts.Client.Rodux.Store)

-- Actions
local Actions = StarterPlayer.StarterPlayerScripts.Client.Rodux.Actions
local InventoryActions = require(Actions.InventoryActions)

-- Constants
local HOTBAR_SIZE = 7
local BACKPACK_SIZE = 21

local Inventory = {}

-- Last inventory sent by the server: { Hotbar, Backpack, EquippedSlot } (numeric keys)
local serverInventory = nil

-- Removes `quantity` of an item from the slots: the pool entry's own stack first, then any stack
local function subtractFromSlots(slotLists, itemId, itemName, quantity)
	local remaining = quantity
	local function take(slots, index, item)
		local taken = math.min(remaining, item.quantity)
		remaining = remaining - taken
		if taken >= item.quantity then
			slots[index] = nil
		else
			local rest = table.clone(item)
			rest.quantity = item.quantity - taken
			slots[index] = rest
		end
	end

	for _, list in ipairs(slotLists) do
		for index = 1, list.size do
			local item = list.slots[index]
			if remaining > 0 and item and item.id == itemId then
				take(list.slots, index, item)
			end
		end
	end
	for _, list in ipairs(slotLists) do
		for index = 1, list.size do
			local item = list.slots[index]
			if remaining > 0 and item and item.itemName == itemName then
				take(list.slots, index, item)
			end
		end
	end
end

local function applyInventory()
	if not serverInventory then return end

	local hotbar = table.clone(serverInventory.Hotbar)
	local backpack = table.clone(serverInventory.Backpack)
	local slotLists = {
		{ slots = backpack, size = BACKPACK_SIZE },
		{ slots = hotbar, size = HOTBAR_SIZE },
	}

	local poolState = Store:getState().CraftingPoolReducer
	for _, entry in ipairs(poolState and poolState.Pool or {}) do
		subtractFromSlots(slotLists, entry.itemId, entry.itemName, entry.quantity)
	end

	Store:dispatch(InventoryActions.setInventory({
		Hotbar = hotbar,
		Backpack = backpack,
		EquippedSlot = serverInventory.EquippedSlot,
	}))
end

function Inventory:Init()
	local InventoryService = Knit.GetService("InventoryService")

	InventoryService.InventoryUpdated:Connect(function(inventory)
		-- Convert string-keyed hotbar to numeric indices
		local convertedHotbar = {}
		for i = 1, HOTBAR_SIZE do
			convertedHotbar[i] = inventory.Hotbar[tostring(i)]
		end

		-- Convert string-keyed backpack to numeric indices
		local convertedBackpack = {}
		for i = 1, BACKPACK_SIZE do
			convertedBackpack[i] = inventory.Backpack[tostring(i)]
		end

		serverInventory = {
			Hotbar = convertedHotbar,
			Backpack = convertedBackpack,
			EquippedSlot = inventory.EquippedSlot,
		}
		applyInventory()
	end)

	-- Items leaving the pool go back to the inventory (the pool code also updates it optimistically)
	Store.changed:connect(function(newState, oldState)
		if newState.CraftingPoolReducer ~= oldState.CraftingPoolReducer then
			applyInventory()
		end
	end)

	InventoryService.ItemEquipped:Connect(function(slot, itemName)
		Store:dispatch(InventoryActions.setEquippedSlot(slot))
	end)

	InventoryService.ItemUnequipped:Connect(function()
		Store:dispatch(InventoryActions.setEquippedSlot(nil))
	end)
end

return Inventory
