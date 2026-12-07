--[=[
	Workbench Application
	Pool-based drag-and-drop crafting system.
	Players drag items into 2 pool slots, recipe auto-matches.
	Recipe cards fill the pool around what is already in it: matching items stay, the others go
	back to the inventory, missing ones are taken (PoolFill.Arrange). Removing one item leaves
	the others.
	While the station crafts (StationStates, see StationCraft) the slots show the ingredients left
	and are locked, a Cancel button replaces Craft, and results pile up in the output slot:
	the player clicks it to take them.
	Mounted as a child of the Backpack's InventoryFrame when CurrentFrame == "Workbench".
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local RunService = game:GetService("RunService")

local Roact = require(ReplicatedStorage.Packages.Roact)
local RoactHooks = require(ReplicatedStorage.Packages.Hooks)
local RoduxHooks = require(ReplicatedStorage.Packages.Roduxhooks)
local Knit = require(ReplicatedStorage.Packages.Knit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Components = Client.Roact.Components
local PanelFrame = require(Components.Frames.PanelFrame)
local TopPanelFrame = require(Components.Frames.TopPanelFrame)
local FancyText = require(Components.Global.FancyText)
local ItemSlot = require(Components.Global.ItemSlot)
local StudBackground = require(Components.Global.StudBackground)
local CloseButton = require(Components.Global.CloseButton)
local TutorialTargets = require(Client.Modules.TutorialTargets)

local RecipeMatcher = require(Client.Modules.CraftingUtils.RecipeMatcher)
local PoolFill = require(Client.Modules.CraftingUtils.PoolFill)
local StationCraft = require(Client.Modules.CraftingUtils.StationCraft)
local Images = require(ReplicatedStorage.Shared.Data.Images)
local ItemData = require(ReplicatedStorage.Shared.Data.Items)

local Store = require(Client.Rodux.Store)
local CraftingPoolActions = require(Client.Rodux.Actions.CraftingPoolActions)

local RecipeList = require(script.Components.RecipeList)

local Config = require(script.Config)

local function WorkbenchApplication(props, hooks)
	local onHoverStart = props.OnHoverStart
	local onHoverEnd = props.OnHoverEnd

	local craftingState = RoduxHooks.useSelector(hooks, function(state)
		return state.CraftingReducer
	end)

	local inventoryState = RoduxHooks.useSelector(hooks, function(state)
		return state.InventoryReducer
	end)

	local craftingPoolState = RoduxHooks.useSelector(hooks, function(state)
		return state.CraftingPoolReducer
	end)

	local pool = craftingPoolState.Pool or {}

	local selectedRecipeId, setSelectedRecipeId = hooks.useState(nil)
	local craftProgress, setCraftProgress = hooks.useState(0)

	local activeSession = craftingState.ActiveSession
	-- This station's craft and output slot (each station crafts on its own)
	local stationState = activeSession and craftingState.StationStates[activeSession.blueprintId]
	local isCrafting = stationState ~= nil and stationState.craft ~= nil
	local recipes = activeSession and activeSession.recipes or {}

	local slot1Ref = hooks.useValue(Roact.createRef())
	local slot2Ref = hooks.useValue(Roact.createRef())

	-- Register drop zones. While crafting, drops are ignored (the item stays in the inventory).
	hooks.useEffect(function()
		local frame1 = slot1Ref.value:getValue()
		local frame2 = slot2Ref.value:getValue()
		local InventoryController = Knit.GetController("InventoryController")
		if not InventoryController then return end

		local ignoreDrop = isCrafting and function() end or nil
		local cleanup1 = frame1 and InventoryController:RegisterDropZone("workbench_slot1", "craft_pool", frame1, ignoreDrop) or nil
		local cleanup2 = frame2 and InventoryController:RegisterDropZone("workbench_slot2", "craft_pool", frame2, ignoreDrop) or nil

		return function()
			if cleanup1 then cleanup1() end
			if cleanup2 then cleanup2() end
		end
	end, { isCrafting })

	-- NOTE: Pool restoration on unmount is handled by InventoryController:CloseBackpack()
	-- We don't restore here to avoid double-restoration race condition

	-- Progress bar: the unit being crafted
	hooks.useEffect(function()
		if not isCrafting then
			setCraftProgress(0)
			return
		end

		local connection = RunService.RenderStepped:Connect(function()
			setCraftProgress((StationCraft.GetUnitProgress(stationState)))
		end)

		return function()
			connection:Disconnect()
		end
	end, { stationState })

	-- Auto-match recipe from pool (prefer the recipe the player clicked)
	local matchedRecipe, maxCraftCount = RecipeMatcher.MatchRecipe(pool, recipes, selectedRecipeId)
	local actualCraftCount = matchedRecipe and maxCraftCount or 1

	-- Aggregate pool items for display (maintain insertion order)
	local aggregated = {}
	local aggregatedOrder = {}
	for _, entry in ipairs(pool) do
		if aggregated[entry.itemName] then
			aggregated[entry.itemName] = aggregated[entry.itemName] + entry.quantity
		else
			aggregated[entry.itemName] = entry.quantity
			table.insert(aggregatedOrder, entry.itemName)
		end
	end

	local function countItem(itemName)
		local total = 0
		for _, item in pairs(inventoryState.Backpack or {}) do
			if item and item.itemName == itemName then
				total = total + (item.quantity or 1)
			end
		end
		for _, item in pairs(inventoryState.Hotbar or {}) do
			if item and item.itemName == itemName then
				total = total + (item.quantity or 1)
			end
		end
		return total
	end

	local function onRecipeSelect(recipeId)
		local recipe = recipes[recipeId]
		if not recipe or isCrafting then return end

		-- Keep what the pool has for this recipe, put the rest back, take the missing ingredients
		setSelectedRecipeId(recipeId)
		PoolFill.Arrange(recipe, PoolFill.GetSetsToFill(recipe))
	end

	local function onCollect()
		local CraftingController = Knit.GetController("CraftingController")
		if CraftingController and activeSession then
			CraftingController:CollectOutput(activeSession.blueprintId)
		end
	end

	local function onCancel()
		local CraftingController = Knit.GetController("CraftingController")
		if CraftingController and activeSession then
			CraftingController:CancelCraft(activeSession.blueprintId)
		end
	end

	local function onCraft()
		if not matchedRecipe then return end
		local CraftingController = Knit.GetController("CraftingController")
		if CraftingController then
			-- The controller empties the pool once the server answered
			CraftingController:CraftItem(matchedRecipe.id, actualCraftCount)
			setSelectedRecipeId(nil)
		end
	end

	-- Removing one item leaves the others; it reappears in the inventory (Inventory sync)
	local function makeCloseHandler(itemName)
		return function()
			Store:dispatch(CraftingPoolActions.removeFromCraftingPool(itemName))
		end
	end

	-- Build top panel children
	local topPanelChildren = {}

	topPanelChildren.Title = Roact.createElement(FancyText, {
		Text = Config.TitleText,
		AnchorPoint = Config.TitleAnchorPoint,
		Position = Config.TitlePosition,
		Size = Config.TitleSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = Config.TitleZIndex,
	})

	-- Build crafting area
	local craftingAreaChildren = {
		UIListLayout = Roact.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = Config.CraftingAreaPadding,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	}

	-- Slot contents: the ingredients left to process while crafting (locked), otherwise the pool
	local slotEntries = {}
	if isCrafting then
		slotEntries = StationCraft.GetRemainingIngredients(stationState)
	else
		for _, itemName in ipairs(aggregatedOrder) do
			table.insert(slotEntries, { itemName = itemName, quantity = aggregated[itemName] })
		end
	end

	-- Build input slot 1
	local slot1Children = {}
	slot1Children.DropZoneOverlay = Roact.createElement("Frame", {
		Name = "DropZoneOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 15,
		[Roact.Ref] = slot1Ref.value,
	})
	slot1Children.UIAspectRatioConstraint = Roact.createElement("UIAspectRatioConstraint", {
		AspectRatio = 1,
	})

	local slot1ItemName = slotEntries[1] and slotEntries[1].itemName
	if slot1ItemName then
		local itemConfig = ItemData.GetItem(slot1ItemName)
		local image = Images[slot1ItemName] or ""
		local displayName = itemConfig and (itemConfig.displayName or itemConfig.name) or slot1ItemName

		slot1Children.Slot = Roact.createElement(ItemSlot, {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Image = image,
			ItemName = displayName,
			Quantity = slotEntries[1].quantity,
			OnHoverStart = onHoverStart,
			OnHoverEnd = onHoverEnd,
			ZIndex = 12,
		})
		slot1Children.RemoveButton = not isCrafting and Roact.createElement(CloseButton, {
			Position = UDim2.fromScale(0.95, 0.05),
			AnchorPoint = Vector2.new(1, 0),
			Size = UDim2.fromScale(0.3, 0.3),
			ZIndex = 17,
			OnClick = makeCloseHandler(slot1ItemName),
		}) or nil
	else
		slot1Children.Slot = Roact.createElement(ItemSlot, {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Image = nil,
			ItemName = nil,
			Quantity = nil,
			ZIndex = 12,
		})
	end

	craftingAreaChildren.InputSlot1 = Roact.createElement("Frame", {
		Name = "InputSlotContainer1",
		Size = Config.SlotSize,
		BackgroundTransparency = 1,
		ZIndex = 12,
		LayoutOrder = 1,
	}, slot1Children)

	-- Build input slot 2
	local slot2Children = {}
	slot2Children.DropZoneOverlay = Roact.createElement("Frame", {
		Name = "DropZoneOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 15,
		[Roact.Ref] = slot2Ref.value,
	})
	slot2Children.UIAspectRatioConstraint = Roact.createElement("UIAspectRatioConstraint", {
		AspectRatio = 1,
	})

	local slot2ItemName = slotEntries[2] and slotEntries[2].itemName
	if slot2ItemName then
		local itemConfig = ItemData.GetItem(slot2ItemName)
		local image = Images[slot2ItemName] or ""
		local displayName = itemConfig and (itemConfig.displayName or itemConfig.name) or slot2ItemName

		slot2Children.Slot = Roact.createElement(ItemSlot, {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Image = image,
			ItemName = displayName,
			Quantity = slotEntries[2].quantity,
			OnHoverStart = onHoverStart,
			OnHoverEnd = onHoverEnd,
			ZIndex = 12,
		})
		slot2Children.RemoveButton = not isCrafting and Roact.createElement(CloseButton, {
			Position = UDim2.fromScale(0.95, 0.05),
			AnchorPoint = Vector2.new(1, 0),
			Size = UDim2.fromScale(0.3, 0.3),
			ZIndex = 17,
			OnClick = makeCloseHandler(slot2ItemName),
		}) or nil
	else
		slot2Children.Slot = Roact.createElement(ItemSlot, {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Image = nil,
			ItemName = nil,
			Quantity = nil,
			ZIndex = 12,
		})
	end

	craftingAreaChildren.InputSlot2 = Roact.createElement("Frame", {
		Name = "InputSlotContainer2",
		Size = Config.SlotSize,
		BackgroundTransparency = 1,
		ZIndex = 12,
		LayoutOrder = 2,
	}, slot2Children)

	craftingAreaChildren.Arrow = Roact.createElement("TextLabel", {
		Size = Config.ArrowSize,
		BackgroundTransparency = 1,
		Text = Config.ArrowText,
		TextColor3 = Config.ArrowColor,
		TextScaled = true,
		FontFace = Config.ArrowFont,
		LayoutOrder = 3,
		ZIndex = 12,
	})

	-- Output slot: the results waiting in the station (click to take them), otherwise a
	-- preview of what the pool would craft
	local storedOutput = stationState and stationState.output
	local shownOutput = storedOutput
	if not shownOutput and not isCrafting and matchedRecipe then
		local recipeOutput = matchedRecipe.outputs[1]
		shownOutput = { itemName = recipeOutput.itemName, quantity = recipeOutput.quantity * actualCraftCount }
	end
	local outputConfig = shownOutput and ItemData.GetItem(shownOutput.itemName)

	craftingAreaChildren.OutputSlot = Roact.createElement("Frame", {
		Name = "OutputSlot",
		Size = Config.SlotSize,
		BackgroundTransparency = 1,
		ZIndex = 12,
		LayoutOrder = 4,
		[Roact.Ref] = TutorialTargets.Ref("WorkbenchOutputSlot"),
	}, {
		UIAspectRatioConstraint = Roact.createElement("UIAspectRatioConstraint", {
			AspectRatio = 1,
		}),
		Slot = Roact.createElement(ItemSlot, {
			Size = UDim2.fromScale(1, 1),
			Image = shownOutput and Images[shownOutput.itemName] or nil,
			ItemName = outputConfig and (outputConfig.displayName or outputConfig.name) or nil,
			Quantity = shownOutput and shownOutput.quantity or nil,
			OnClick = storedOutput and onCollect or nil,
			OnHoverStart = onHoverStart,
			OnHoverEnd = onHoverEnd,
			ZIndex = 12,
		}),
	})

	topPanelChildren.CraftingArea = Roact.createElement("Frame", {
		Size = Config.CraftingAreaSize,
		Position = Config.CraftingAreaPosition,
		AnchorPoint = Config.CraftingAreaAnchorPoint,
		BackgroundTransparency = 1,
		ZIndex = 12,
	}, craftingAreaChildren)

	local function createStationButton(text, color, onClick, ref)
		return Roact.createElement("TextButton", {
			Size = Config.CraftButtonSize,
			Position = Config.CraftButtonPosition,
			AnchorPoint = Config.CraftButtonAnchorPoint,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = text,
			TextColor3 = Config.CraftButtonTextColor,
			TextScaled = true,
			FontFace = Config.CraftButtonFont,
			ZIndex = 14,
			AutoButtonColor = false,
			[Roact.Ref] = ref,
			[Roact.Event.MouseButton1Click] = onClick,
		}, {
			UICorner = Roact.createElement("UICorner", {
				CornerRadius = Config.CraftButtonCornerRadius,
			}),
			StudBackground = Roact.createElement(StudBackground, {
				ZIndex = 12,
				BackgroundColor = color,
				ImageTransparency = Config.CraftButtonStudImageTransparency,
				CornerRadius = Config.CraftButtonCornerRadius,
			}),
			UIPadding = Roact.createElement("UIPadding", {
				PaddingLeft = Config.CraftButtonPaddingH,
				PaddingRight = Config.CraftButtonPaddingH,
				PaddingTop = Config.CraftButtonPaddingV,
				PaddingBottom = Config.CraftButtonPaddingV,
			}),
		})
	end

	-- Craft button (a new craft needs the output slot empty or holding the same result),
	-- Cancel button while crafting
	if isCrafting then
		topPanelChildren.CancelButton = createStationButton(Config.CancelButtonText, Config.CancelButtonColor, onCancel)
	elseif matchedRecipe and #pool > 0 and StationCraft.CanStart(stationState, matchedRecipe) then
		topPanelChildren.CraftButton = createStationButton(
			Config.CraftButtonText, Config.CraftButtonColor, onCraft,
			TutorialTargets.Ref("WorkbenchCraftButton_" .. matchedRecipe.id)
		)
	end

	-- Craft status: "3/10 · 4:12"
	topPanelChildren.CraftStatus = isCrafting and Roact.createElement("TextLabel", {
		Size = Config.StatusSize,
		Position = Config.StatusPosition,
		AnchorPoint = Config.StatusAnchorPoint,
		BackgroundTransparency = 1,
		Text = StationCraft.GetStatusText(stationState) or "",
		TextColor3 = Config.StatusTextColor,
		TextScaled = true,
		FontFace = Config.StatusFont,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 14,
	}, {
		UIStroke = Roact.createElement("UIStroke", {
			Color = Config.StatusStrokeColor,
			Thickness = Config.StatusStrokeThickness,
		}),
	}) or nil

	-- Progress bar: the unit being crafted
	if isCrafting then
		topPanelChildren.ProgressBar = Roact.createElement("Frame", {
			Size = Config.ProgressBarSize,
			Position = Config.ProgressBarPosition,
			AnchorPoint = Config.ProgressBarAnchorPoint,
			BackgroundColor3 = Config.ProgressBarBackgroundColor,
			BorderSizePixel = 0,
			ZIndex = 13,
			ClipsDescendants = true,
		}, {
			UICorner = Roact.createElement("UICorner", {
				CornerRadius = Config.ProgressBarCornerRadius,
			}),
			Fill = Roact.createElement("Frame", {
				Size = UDim2.fromScale(craftProgress, 1),
				BackgroundColor3 = Config.ProgressBarFillColor,
				BorderSizePixel = 0,
				ZIndex = 14,
			}, {
				UICorner = Roact.createElement("UICorner", {
					CornerRadius = Config.ProgressBarCornerRadius,
				}),
			}),
		})
	end

	return Roact.createFragment({
		WorkbenchPanel = Roact.createElement(PanelFrame, {
			Name = "WorkbenchPanel",
			AnchorPoint = Config.PanelAnchorPoint,
			Position = Config.PanelPosition,
			Size = Config.PanelSize,
			AspectRatio = Config.PanelAspectRatio,
			Title = "Recipes",
			ZIndex = 11,
		}, {
			RecipeList = Roact.createElement(RecipeList, {
				Size = UDim2.fromScale(1, 1),
				Recipes = recipes,
				OnRecipeSelect = onRecipeSelect,
				OnRemove = nil,
				SelectedRecipeId = matchedRecipe and matchedRecipe.id or nil,
				CountItem = countItem,
				ZIndex = 12,
			}),
		}),

		WorkbenchTopPanel = Roact.createElement(TopPanelFrame, {
			Name = "WorkbenchTopPanel",
			AnchorPoint = Config.TopPanelAnchorPoint,
			Position = Config.TopPanelPosition,
			Size = Config.TopPanelSize,
			ZIndex = 11,
		}, topPanelChildren),
	})
end

WorkbenchApplication = RoactHooks.new(Roact)(WorkbenchApplication)
return WorkbenchApplication
