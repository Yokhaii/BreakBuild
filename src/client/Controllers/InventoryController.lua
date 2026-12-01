--[=[
	InventoryController
	Handles inventory input, drag-and-drop, and service communication.
	Drag-and-drop uses a generic drop zone registry so any UI (backpack, workbench, etc.)
	can participate. Swaps are optimistic on the client for instant feedback.
	Also plays the hold pose (Humanoid_ToolHold) while the character holds an item.
]=]

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local GuiService = game:GetService("GuiService")

-- Knit packages
local Packages = ReplicatedStorage.Packages
local Knit = require(Packages.Knit)
local Animation = require(Packages.Animation)

-- Player
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Rodux
local Store = require(StarterPlayer.StarterPlayerScripts.Client.Rodux.Store)
local Actions = StarterPlayer.StarterPlayerScripts.Client.Rodux.Actions
local InventoryActions = require(Actions.InventoryActions)
local UIActions = require(Actions.UIActions)
local DropPromptActions = require(Actions.DropPromptActions)

-- Data
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local Images = require(ReplicatedStorage.Shared.Data.Images)

-- Set once at KnitStart
local isDevPlayer = false

-- InventoryController
local InventoryController = Knit.CreateController({
	Name = "InventoryController",
})

-- Constants
local TOGGLE_BACKPACK_KEYS = {
	Enum.KeyCode.Backquote,
	Enum.KeyCode.B,
}
local HOLD_ANIMATION = "Humanoid_ToolHold"
local EQUIPPED_SUFFIX = "_Equipped" -- InventoryService names the held model "<ItemName>_Equipped"
local DROP_KEY = Enum.KeyCode.G
local HAMMER_KEY = Enum.KeyCode.H
local HOTBAR_SIZE = 7
local BACKPACK_SIZE = 21
local DRAG_CLONE_SIZE = UDim2.fromOffset(66, 68)
local DRAG_START_DISTANCE = 10 -- Pixels the pointer moves on a HUD hotbar slot before it becomes a drag
local SLOT_CLICK_GUARD = 0.15 -- Seconds after a drag during which a hotbar click is ignored
local HOTBAR_KEYCODES = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
}

-- Private variables
local InventoryService

-- Drag state
local dragState = {
	isDragging = false,
	dragClone = nil,
	sourceGridIndex = nil,
	item = nil,
	onDrop = nil, -- optional callback(targetZone) for non-inventory drag sources (e.g. chest)
}

-- Generic drop zone registry: key = unique id, value = { gridIndex, absPosition, absSize }
local dropZones = {}

-- Inventory UI areas (backpack frame, HUD hotbar): releasing a drag outside all of them drops the item
local dragSurfaces = {}

-- Press on a HUD hotbar slot that becomes a drag once the pointer moves: { slot, item, startPosition }
local pendingHotbarPress = nil
local lastDragEndedAt = 0
local nextDropPromptId = 0

--|| Private Functions ||--

local function getInventoryState()
	return Store:getState().InventoryReducer
end

local function createDragClone(item)
	local clone = Instance.new("ImageLabel")
	clone.Name = "DragClone"
	clone.Size = DRAG_CLONE_SIZE
	clone.AnchorPoint = Vector2.new(0.5, 0.5)
	clone.BackgroundTransparency = 1
	clone.BorderSizePixel = 0
	clone.ZIndex = 1000
	clone.ScaleType = Enum.ScaleType.Fit
	clone.Image = Images[item.itemName] or ""

	return clone
end

local function updateDragPosition()
	if not dragState.isDragging or not dragState.dragClone then return end

	local mousePos = UserInputService:GetMouseLocation()
	dragState.dragClone.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
end

local function findDropZoneAtPosition(mouseX, mouseY)
	local inset = game:GetService("GuiService"):GetGuiInset()
	local adjustedY = mouseY - inset.Y

	for _, zone in pairs(dropZones) do
		local obj = zone.object
		if obj and obj.Parent then
			local pos = obj.AbsolutePosition
			local size = obj.AbsoluteSize
			if mouseX >= pos.X and mouseX <= pos.X + size.X
				and adjustedY >= pos.Y and adjustedY <= pos.Y + size.Y then
				return zone
			end
		end
	end
	return nil
end

local function isRendered(object: GuiObject, root: GuiObject): boolean
	local current = object
	while current and current ~= root.Parent do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		end
		current = current.Parent
	end
	return true
end

local function isOverDragSurface(mouseX, mouseY): boolean
	local adjustedY = mouseY - GuiService:GetGuiInset().Y

	local function contains(object)
		local pos = object.AbsolutePosition
		local size = object.AbsoluteSize
		return mouseX >= pos.X and mouseX <= pos.X + size.X
			and adjustedY >= pos.Y and adjustedY <= pos.Y + size.Y
	end

	for _, surface in pairs(dragSurfaces) do
		if surface.Parent and isRendered(surface, surface) and contains(surface) then
			return true
		end
		if surface.Parent then
			for _, descendant in ipairs(surface:GetDescendants()) do
				if descendant:IsA("GuiObject") and contains(descendant) and isRendered(descendant, surface) then
					return true
				end
			end
		end
	end
	return false
end

local function getGridItem(gridIndex: number)
	local state = getInventoryState()
	if gridIndex <= BACKPACK_SIZE then
		return state.Backpack[gridIndex]
	end
	return state.Hotbar[gridIndex - BACKPACK_SIZE]
end

local function showNotDropable()
	local TextNotificationController = Knit.GetController("TextNotificationController")
	if TextNotificationController then
		TextNotificationController:Show("This item can't be dropped")
	end
end

-- Optimistic update, then the server tosses the items in front of the player
local function dropFromGrid(gridIndex: number, item, quantity: number)
	if quantity >= item.quantity then
		Store:dispatch(InventoryActions.removeGridSlot(gridIndex))
	else
		local remaining = table.clone(item)
		remaining.quantity = item.quantity - quantity
		Store:dispatch(InventoryActions.restoreGridSlot(gridIndex, remaining))
	end

	InventoryService:DropItem(item.id, quantity)
end

-- Stack released outside the inventory UI: drop all of it, or ask how many on touch
local function requestDrop(gridIndex: number, item, askQuantity: boolean)
	local itemConfig = ItemData.GetItem(item.itemName)
	if not itemConfig or not itemConfig.dropable then
		showNotDropable()
		return
	end

	if askQuantity and item.quantity > 1 then
		nextDropPromptId += 1
		Store:dispatch(DropPromptActions.setDropPrompt({
			id = nextDropPromptId,
			itemId = item.id,
			itemName = item.itemName,
			gridIndex = gridIndex,
			maxQuantity = item.quantity,
		}))
	else
		dropFromGrid(gridIndex, item, item.quantity)
	end
end

local function cancelDrag()
	if not dragState.isDragging then return end

	if dragState.dragClone then
		dragState.dragClone:Destroy()
	end

	dragState.isDragging = false
	dragState.dragClone = nil
	dragState.sourceGridIndex = nil
	dragState.item = nil
	dragState.onDrop = nil
	lastDragEndedAt = os.clock()
end

local function endDrag(inputType: Enum.UserInputType?)
	if not dragState.isDragging then return end

	local mousePos = UserInputService:GetMouseLocation()
	local targetZone = findDropZoneAtPosition(mousePos.X, mousePos.Y)
	local targetGridIndex = targetZone and targetZone.gridIndex

	if dragState.onDrop then
		-- Source has a custom handler (e.g. drag from chest slot).
		-- Pass the target zone so the handler can decide what to do.
		dragState.onDrop(targetZone)
	elseif not targetZone and dragState.sourceGridIndex and not isOverDragSurface(mousePos.X, mousePos.Y) then
		-- Released outside the inventory UI: drop the stack in the world
		requestDrop(dragState.sourceGridIndex, dragState.item, inputType == Enum.UserInputType.Touch)
	elseif targetZone and targetZone.onDrop then
		-- Target has a custom drop handler (e.g. chest deposit).
		local item = dragState.item
		local fromIdx = dragState.sourceGridIndex
		targetZone.onDrop(item, fromIdx)
	elseif targetGridIndex == "craft_pool" then
		-- Crafting pool: add item to pool and clear inventory slot
		local item = dragState.item
		local fromIdx = dragState.sourceGridIndex
		if item and fromIdx then
			local CraftingPoolActions = require(StarterPlayer.StarterPlayerScripts.Client.Rodux.Actions.CraftingPoolActions)

			-- Check if this is inventory crafting (single slot only)
			if targetZone.id == "inventory_craft_pool" then
				local poolState = Store:getState().CraftingPoolReducer
				if poolState and poolState.Pool and #poolState.Pool > 0 then
					-- Pool already has items, reject the drop
					cancelDrag()
					return
				end
			end

			Store:dispatch(CraftingPoolActions.addToCraftingPool(item.itemName, item.quantity, item.id, fromIdx))
			Store:dispatch(InventoryActions.removeGridSlot(fromIdx))
		end
	elseif targetGridIndex == -1 then
		-- Trash zone: remove the item
		local item = dragState.item
		local fromIdx = dragState.sourceGridIndex
		Store:dispatch(InventoryActions.removeGridSlot(fromIdx))
		task.spawn(function()
			InventoryService:DevRemoveItem(item.id)
		end)
	elseif targetGridIndex and targetGridIndex ~= dragState.sourceGridIndex then
		Store:dispatch(InventoryActions.swapGridSlots(dragState.sourceGridIndex, targetGridIndex))

		local fromIdx = dragState.sourceGridIndex
		task.spawn(function()
			InventoryService:SwapGridSlots(fromIdx, targetGridIndex)
		end)
	end

	if dragState.dragClone then
		dragState.dragClone:Destroy()
	end

	dragState.isDragging = false
	dragState.dragClone = nil
	dragState.sourceGridIndex = nil
	dragState.item = nil
	dragState.onDrop = nil
	lastDragEndedAt = os.clock()
end

local function startDrag(gridIndex: number, item)
	dragState.isDragging = true
	dragState.sourceGridIndex = gridIndex
	dragState.item = item

	local clone = createDragClone(item)

	local screenGui = playerGui:FindFirstChild("GameScreenGui")
	if screenGui then
		clone.Parent = screenGui
	else
		for _, gui in ipairs(playerGui:GetChildren()) do
			if gui:IsA("ScreenGui") then
				clone.Parent = gui
				break
			end
		end
	end

	dragState.dragClone = clone
	updateDragPosition()
end

-- A HUD hotbar press becomes a drag once the pointer has moved far enough
local function updatePendingPress()
	local press = pendingHotbarPress
	if not press then return end

	local mousePos = UserInputService:GetMouseLocation()
	if not press.startPosition then
		-- Sampled a frame after the press so touch positions are up to date
		press.startPosition = mousePos
		return
	end

	if (mousePos - press.startPosition).Magnitude < DRAG_START_DISTANCE then return end

	pendingHotbarPress = nil
	if dragState.isDragging or getInventoryState().BackpackOpen then return end
	startDrag(BACKPACK_SIZE + press.slot, press.item)
end

local function toggleBackpack()
	local state = getInventoryState()
	local newState = not state.BackpackOpen

	if dragState.isDragging then
		cancelDrag()
	end

	Store:dispatch(InventoryActions.setBackpackOpen(newState))
	Store:dispatch(InventoryActions.setDevPickerOpen(newState and isDevPlayer))

	if not newState then
		local uiState = Store:getState().UIReducer
		if uiState.CurrentFrame == "Workbench" or uiState.CurrentFrame == "Furnace"
			or uiState.CurrentFrame == "Chest" or uiState.CurrentFrame == "Shop" then
			Store:dispatch(UIActions.setCurrentFrame("HUD"))
		end

		local CraftingController = Knit.GetController("CraftingController")
		if CraftingController and CraftingController:HasActiveSession() then
			CraftingController:EndSession()
		end

		local ChestController = Knit.GetController("ChestController")
		if ChestController and ChestController:GetCurrentChestId() then
			ChestController:CloseChest()
		end

		local ShopController = Knit.GetController("ShopController")
		if ShopController and ShopController:IsShopOpen() then
			ShopController:CloseShop()
		end

		-- ALWAYS restore crafting pool items to inventory when backpack closes
		local CraftingPoolActions = require(StarterPlayer.StarterPlayerScripts.Client.Rodux.Actions.CraftingPoolActions)
		local poolState = Store:getState().CraftingPoolReducer
		if poolState and poolState.Pool and #poolState.Pool > 0 then
			-- Save pool snapshot before clearing (prevent race conditions)
			local poolSnapshot = {}
			for _, entry in ipairs(poolState.Pool) do
				table.insert(poolSnapshot, entry)
			end

			-- Clear pool FIRST to prevent double-restoration
			Store:dispatch(CraftingPoolActions.clearCraftingPool())

			-- Get fresh inventory state after pool clear
			local inventoryState = Store:getState().InventoryReducer

			-- Aggregate pool items by gridIndex (same slot may have multiple entries)
			local slotTotals = {}
			for _, entry in ipairs(poolSnapshot) do
				if entry.gridIndex and entry.itemId then
					if not slotTotals[entry.gridIndex] then
						slotTotals[entry.gridIndex] = { itemId = entry.itemId, itemName = entry.itemName, totalQuantity = 0 }
					end
					slotTotals[entry.gridIndex].totalQuantity = slotTotals[entry.gridIndex].totalQuantity + entry.quantity
				end
			end

			-- Restore aggregated amounts to each slot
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
		end
	end
end

local function onInputBegan(input, gameProcessed)
	if gameProcessed then return end

	-- Toggle backpack
	for _, key in ipairs(TOGGLE_BACKPACK_KEYS) do
		if input.KeyCode == key then
			toggleBackpack()
			break
		end
	end

	local state = getInventoryState()

	-- Block equip/drop when inventory overlay is open
	if state.BackpackOpen then return end

	-- Drop one of the equipped item
	if input.KeyCode == DROP_KEY then
		local equippedItem = state.EquippedSlot and state.Hotbar[state.EquippedSlot]
		if equippedItem then
			local itemConfig = ItemData.GetItem(equippedItem.itemName)
			if itemConfig and itemConfig.dropable then
				InventoryService:DropEquippedItem()
			else
				showNotDropable()
			end
		end
	end

	-- Hammer key
	if input.KeyCode == HAMMER_KEY then
		if state.HammerAvailable then
			InventoryController:ToggleEquipSlot(0)
		end
	end

end

local function onInputEnded(input, gameProcessed)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		pendingHotbarPress = nil
		if dragState.isDragging then
			endDrag(input.UserInputType)
		end
	end
end

--|| Held item pose ||--

-- The default Animate script only plays its "toolnone" hold animation for a Tool whose Handle
-- is a direct child. Our held items are welded models (Handle inside), so it never does:
-- play the same animation while an "<Item>_Equipped" model is in the character.
local function isHeldItem(child: Instance): boolean
	return child:IsA("Model") and string.sub(child.Name, -#EQUIPPED_SUFFIX) == EQUIPPED_SUFFIX
end

local function watchHeldItem(character: Model)
	local holding = false

	-- Deferred: switching items removes the old model and adds the new one in a row
	local function refresh()
		local nowHolding = false
		for _, child in ipairs(character:GetChildren()) do
			if isHeldItem(child) then
				nowHolding = true
				break
			end
		end
		if nowHolding == holding or not character.Parent then return end
		holding = nowHolding
		if holding then
			Animation:PlayAnim(HOLD_ANIMATION, character)
		else
			Animation:StopAnim(HOLD_ANIMATION, character)
		end
	end

	character.ChildAdded:Connect(function(child)
		if isHeldItem(child) then
			task.defer(refresh)
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if isHeldItem(child) then
			task.defer(refresh)
		end
	end)
	refresh()
end

--|| Public Functions ||--

-- Starts a drag from a chest slot. When dropped onto an inventory slot (gridIndex >= 1)
-- it calls ChestController:WithdrawItem. Dropping elsewhere cancels silently.
function InventoryController:StartDragFromChest(item)
	if dragState.isDragging then return end
	if not getInventoryState().BackpackOpen then return end

	dragState.isDragging = true
	dragState.sourceGridIndex = nil
	dragState.item = item
	dragState.onDrop = function(targetZone)
		local targetGridIndex = targetZone and targetZone.gridIndex
		if targetGridIndex and targetGridIndex >= 1 then
			local ChestController = Knit.GetController("ChestController")
			if ChestController then
				ChestController:WithdrawItem(item.itemName, item.quantity, item.id)
			end
		end
	end

	local clone = createDragClone(item)

	local screenGui = playerGui:FindFirstChild("GameScreenGui")
	if screenGui then
		clone.Parent = screenGui
	else
		for _, gui in ipairs(playerGui:GetChildren()) do
			if gui:IsA("ScreenGui") then
				clone.Parent = gui
				break
			end
		end
	end

	dragState.dragClone = clone
	updateDragPosition()
end

function InventoryController:StartDrag(gridIndex: number, item)
	if dragState.isDragging then return end
	if not getInventoryState().BackpackOpen then return end

	startDrag(gridIndex, item)
end

-- Mouse/touch down on a HUD hotbar slot (backpack closed): a click equips, a drag moves or drops
function InventoryController:BeginHotbarPress(slot: number, item)
	if dragState.isDragging or getInventoryState().BackpackOpen then return end
	pendingHotbarPress = { slot = slot, item = item, startPosition = nil }
end

-- True while (or right after) a drag, so releasing it on a hotbar slot doesn't toggle equip
function InventoryController:ShouldIgnoreSlotClick(): boolean
	return dragState.isDragging or os.clock() - lastDragEndedAt < SLOT_CLICK_GUARD
end

-- Inventory UI area: releasing a dragged stack outside every surface drops it in the world
function InventoryController:RegisterDragSurface(id: string, guiObject: GuiObject)
	dragSurfaces[id] = guiObject

	return function()
		if dragSurfaces[id] == guiObject then
			dragSurfaces[id] = nil
		end
	end
end

-- Drop prompt (touch): drop `quantity` of the prompted stack
function InventoryController:ConfirmDropPrompt(quantity: number)
	local prompt = Store:getState().DropPromptReducer.Prompt
	Store:dispatch(DropPromptActions.setDropPrompt(nil))
	if not prompt then return end

	local item = getGridItem(prompt.gridIndex)
	if not item or item.id ~= prompt.itemId then return end

	dropFromGrid(prompt.gridIndex, item, math.clamp(math.floor(quantity), 1, item.quantity))
end

function InventoryController:CancelDropPrompt()
	Store:dispatch(DropPromptActions.setDropPrompt(nil))
end

-- onDrop: optional function(item, fromGridIndex) called instead of the default swap/trash logic.
function InventoryController:RegisterDropZone(id: string, gridIndex: number, guiObject: GuiObject, onDrop)
	dropZones[id] = {
		id = id,
		gridIndex = gridIndex,
		object = guiObject,
		onDrop = onDrop,
	}

	return function()
		dropZones[id] = nil
	end
end

function InventoryController:UnregisterDropZone(id: string)
	dropZones[id] = nil
end

function InventoryController:ToggleEquipSlot(slot: number)
	local state = getInventoryState()
	if state.BackpackOpen then return end

	if state.EquippedSlot == slot then
		InventoryService:UnequipItem()
	else
		InventoryService:EquipItem(slot)
	end
end

function InventoryController:GetInventory()
	return getInventoryState()
end

function InventoryController:IsBackpackOpen(): boolean
	return getInventoryState().BackpackOpen
end

function InventoryController:IsDragging(): boolean
	return dragState.isDragging
end

function InventoryController:OpenBackpack()
	Store:dispatch(InventoryActions.setBackpackOpen(true))
end

function InventoryController:OpenBackpackFromHUD()
	Store:dispatch(InventoryActions.setBackpackOpen(true))
	Store:dispatch(InventoryActions.setDevPickerOpen(isDevPlayer))
end

function InventoryController:CloseBackpack()
	if dragState.isDragging then
		cancelDrag()
	end
	Store:dispatch(InventoryActions.setBackpackOpen(false))
	Store:dispatch(InventoryActions.setDevPickerOpen(false))

	local uiState = Store:getState().UIReducer
	if uiState.CurrentFrame == "Workbench" or uiState.CurrentFrame == "Furnace"
		or uiState.CurrentFrame == "Chest" or uiState.CurrentFrame == "Shop" then
		Store:dispatch(UIActions.setCurrentFrame("HUD"))
	end

	local CraftingController = Knit.GetController("CraftingController")
	if CraftingController and CraftingController:HasActiveSession() then
		CraftingController:EndSession()
	end

	local ChestController = Knit.GetController("ChestController")
	if ChestController and ChestController:GetCurrentChestId() then
		ChestController:CloseChest()
	end

	local ShopController = Knit.GetController("ShopController")
	if ShopController and ShopController:IsShopOpen() then
		ShopController:CloseShop()
	end
end

function InventoryController:GetItemConfig(itemName: string)
	return ItemData.GetItem(itemName)
end

--|| Initialization ||--

function InventoryController:KnitStart()
	InventoryService = Knit.GetService("InventoryService")
	local KeybindController = Knit.GetController("KeybindController")

	-- Hotbar number keys 1-7: only fires when backpack is closed
	for slot = 1, HOTBAR_SIZE do
		local capturedSlot = slot
		KeybindController:Register(
			"inventory_hotbar_" .. slot,
			HOTBAR_KEYCODES[slot],
			function()
				InventoryController:ToggleEquipSlot(capturedSlot)
			end,
			{
				condition = function()
					return not getInventoryState().BackpackOpen
				end,
			}
		)
	end

	InventoryService:IsDevPlayer():andThen(function(result)
		isDevPlayer = result

		UserInputService.InputBegan:Connect(onInputBegan)
		UserInputService.InputEnded:Connect(onInputEnded)
	end)

	RunService.RenderStepped:Connect(function()
		updatePendingPress()
		updateDragPosition()
	end)

	player.CharacterAdded:Connect(watchHeldItem)
	if player.Character then
		watchHeldItem(player.Character)
	end
end

return InventoryController
