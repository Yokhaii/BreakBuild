--[=[
	DevItemPicker Component
	Dev-only panel that appears to the left of any parent panel.
	Shows all items in the game and lets devs give themselves any item on click.
	Registers itself as a drop zone so dragged items can be "trashed" onto it.
	"Clear inventory" button on top empties the whole inventory (second click confirms).
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Roact = require(ReplicatedStorage.Packages.Roact)
local RoactHooks = require(ReplicatedStorage.Packages.Hooks)
local Knit = require(ReplicatedStorage.Packages.Knit)

local Components = StarterPlayer.StarterPlayerScripts.Client.Roact.Components
local RightPanel = require(Components.Frames.RightPanel)
local ItemSlot = require(Components.Global.ItemSlot)
local DevButton = require(StarterPlayer.StarterPlayerScripts.Client.Roact.Applications.MobSpawner.Components.DevButton)

local DEFAULT_ITEM_ICON = "rbxassetid://95016840981722"

local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local Images = require(ReplicatedStorage.Shared.Data.Images)

local Config = require(script.Config)

local sortedItems
local function getSortedItems()
	if sortedItems then return sortedItems end
	local items = {}
	for _, itemConfig in pairs(ItemData.Items) do
		table.insert(items, itemConfig)
	end
	table.sort(items, function(a, b)
		local typeOrder = { Tool = 1, Block = 2, Ore = 3, Blueprint = 4, Structure = 5 }
		local aOrder = typeOrder[a.type] or 99
		local bOrder = typeOrder[b.type] or 99
		if aOrder ~= bOrder then
			return aOrder < bOrder
		end
		return (a.displayName or a.name) < (b.displayName or b.name)
	end)
	sortedItems = items
	return items
end

local function DevItemPicker(props, hooks)
	local frameRef = hooks.useValue(Roact.createRef())
	local confirmingClear, setConfirmingClear = hooks.useState(false)

	-- The confirm state times out so a later single click never clears by surprise
	hooks.useEffect(function()
		if not confirmingClear then return end
		-- A flag, not task.cancel: the reset itself runs this cleanup from inside the delayed thread
		local cancelled = false
		task.delay(Config.ClearConfirmTime, function()
			if not cancelled then
				setConfirmingClear(false)
			end
		end)
		return function()
			cancelled = true
		end
	end, { confirmingClear })

	hooks.useEffect(function()
		local frame = frameRef.value:getValue()
		if not frame then return end

		local InventoryController = Knit.GetController("InventoryController")
		if not InventoryController then return end

		local cleanup = InventoryController:RegisterDropZone("dev_trash", -1, frame)
		return cleanup
	end, {})

	local items = getSortedItems()

	local function handleItemClick(itemName)
		local InventoryService = Knit.GetService("InventoryService")
		if InventoryService then
			InventoryService:AddItemAdmin(itemName, 1)
		end
	end

	local function handleClearClick()
		if not confirmingClear then
			setConfirmingClear(true)
			return
		end
		setConfirmingClear(false)
		local InventoryService = Knit.GetService("InventoryService")
		if InventoryService then
			InventoryService:DevClearInventory()
		end
	end

	local gridChildren = {
		UIGridLayout = Roact.createElement("UIGridLayout", {
			CellSize = UDim2.fromScale(1 / Config.GridColumns - 0.03, 1 / Config.GridColumns - 0.03),
			CellPadding = Config.CellPadding,
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	}

	for i, itemConfig in ipairs(items) do
		local itemImage = Images[itemConfig.name]
		local resolvedImage = (itemImage and itemImage ~= "rbxassetid://0") and itemImage or DEFAULT_ITEM_ICON

		gridChildren["Item_" .. itemConfig.name] = Roact.createElement(ItemSlot, {
			Name = itemConfig.name,
			ItemName = itemConfig.displayName or itemConfig.name,
			Image = resolvedImage,
			ZIndex = 13,
			LayoutOrder = i,
			CornerRadius = Config.SlotCornerRadius,
			BackgroundColor = Config.SlotBackgroundColor,
			StudImageTransparency = Config.SlotStudImageTransparency,
			StrokeColor = Config.SlotStrokeColor,
			StrokeThickness = Config.SlotStrokeThickness,
			StrokeTransparency = Config.SlotStrokeTransparency,
			OnClick = function()
				handleItemClick(itemConfig.name)
			end,
		})
	end

	return Roact.createElement(RightPanel, {
		Name = "DevItemPicker",
		AnchorPoint = Config.FrameAnchorPoint,
		Position = Config.FramePosition,
		Size = Config.FrameSize,
		AspectRatio = Config.AspectRatio,
		ZIndex = 11,
		[Roact.Ref] = frameRef.value,
	}, {
		ClearButton = Roact.createElement(DevButton, {
			Text = confirmingClear and Config.ClearConfirmText or Config.ClearText,
			Color = confirmingClear and Config.ClearConfirmColor or Config.ClearColor,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = Config.ClearButtonPosition,
			Size = Config.ClearButtonSize,
			ZIndex = 14,
			OnClick = handleClearClick,
		}),
		ScrollFrame = Roact.createElement("ScrollingFrame", {
			Name = "ItemGrid",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = Config.GridPosition,
			Size = Config.GridSize,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = true,
			ScrollBarThickness = 4,
			ScrollBarImageColor3 = Color3.fromRGB(200, 200, 200),
			ScrollBarImageTransparency = 0.3,
			CanvasSize = UDim2.fromScale(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ZIndex = 14,
		}, gridChildren),
	})
end

DevItemPicker = RoactHooks.new(Roact)(DevItemPicker)
return DevItemPicker
