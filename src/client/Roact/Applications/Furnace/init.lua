--[=[
	Furnace Application
	Pool-based drag-and-drop crafting system with fuel-tier support.
	Layout: ingredient slots in a row on top (count from the station tier), ONE fuel slot below.
	The pool holds the ingredients (dropped on the ingredient row), recipe auto-matches.
	The fuel slot is the station's own (station state fuel, saved on the server): fuel dropped
	on it (or a fuel-only item dropped on the ingredients) stays in the Furnace when the UI
	closes, crafts burn from it. One fuel type: a different fuel swaps the slot.
	Recipe cards fill the pool around what is already in it (PoolFill.Arrange) and top up the
	fuel slot from the inventory (PoolFill.PlanFuel); clicking the matched recipe adds a set.
	While the station crafts (StationStates, see StationCraft) the input area shows the ingredients
	left and is locked, a Cancel button replaces Smelt, and results pile up in the output slot:
	the player clicks it to take them.
	Mounted as a child of the Backpack's InventoryFrame when CurrentFrame == "Furnace".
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
local RecipeFilter = require(Components.Crafting.RecipeFilter)
local TopPanelFrame = require(Components.Frames.TopPanelFrame)
local FancyText = require(Components.Global.FancyText)
local ItemSlot = require(Components.Global.ItemSlot)
local StudBackground = require(Components.Global.StudBackground)
local CloseButton = require(Components.Global.CloseButton)

local RecipeMatcher = require(Client.Modules.CraftingUtils.RecipeMatcher)
local PoolFill = require(Client.Modules.CraftingUtils.PoolFill)
local StationCraft = require(Client.Modules.CraftingUtils.StationCraft)
local TutorialTargets = require(Client.Modules.TutorialTargets)
local Images = require(ReplicatedStorage.Shared.Data.Images)
local Recipes = require(ReplicatedStorage.Shared.Data.Recipes)
local ItemData = require(ReplicatedStorage.Shared.Data.Items)

local Store = require(Client.Rodux.Store)
local CraftingPoolActions = require(Client.Rodux.Actions.CraftingPoolActions)
local InventoryActions = require(Client.Rodux.Actions.InventoryActions)

local RecipeList = require(script.Components.RecipeList)

local Config = require(script.Config)

-- Whether a station recipe uses the item as an ingredient (Coal for Steel, Log for Charcoal)
local function isIngredientAt(recipes, itemName)
	for _, recipe in pairs(recipes) do
		for _, input in ipairs(recipe.inputs) do
			if not input.fuelTier and input.itemName == itemName then
				return true
			end
		end
	end
	return false
end

local function getFuelInput(recipe)
	for _, input in ipairs(recipe and recipe.inputs or {}) do
		if input.fuelTier then
			return input
		end
	end
	return nil
end

local function showError(message)
	local TextNotificationController = Knit.GetController("TextNotificationController")
	if TextNotificationController then
		TextNotificationController:Show(message, Config.ErrorColor)
	end
end

-- Drop on the fuel slot: the stack goes into the station's fuel slot (a different fuel there
-- comes back to the inventory: one fuel type per smelt)
local function onFuelDrop(item)
	if not item then return end
	local itemConfig = ItemData.GetItem(item.itemName)
	if not (itemConfig and itemConfig.fuelValue) then
		showError(Config.NotFuelMessage)
		return
	end

	local CraftingController = Knit.GetController("CraftingController")
	if CraftingController then
		CraftingController:AddFuel(item.itemName, item.quantity)
	end
end

-- Drop on the ingredient row: into the pool, unless the item can only be fuel here (Planks):
-- then it goes into the fuel slot
local function onIngredientDrop(item, fromIdx)
	if not item or not fromIdx then return end

	local session = Store:getState().CraftingReducer.ActiveSession
	local itemConfig = ItemData.GetItem(item.itemName)
	if itemConfig and itemConfig.fuelValue and not isIngredientAt(session and session.recipes or {}, item.itemName) then
		onFuelDrop(item)
		return
	end

	Store:dispatch(CraftingPoolActions.addToCraftingPool(item.itemName, item.quantity, item.id, fromIdx))
	Store:dispatch(InventoryActions.removeGridSlot(fromIdx))
end


local function FurnaceApplication(props, hooks)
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
	local activeFilter, setActiveFilter = hooks.useState(nil) -- one tier at a time, nil = all recipes
	local craftProgress, setCraftProgress = hooks.useState(0)

	local activeSession = craftingState.ActiveSession
	-- This station's craft and output slot (each station crafts on its own)
	local stationState = activeSession and craftingState.StationStates[activeSession.blueprintId]
	local isCrafting = stationState ~= nil and stationState.craft ~= nil
	local stationFuel = stationState and stationState.fuel
	local recipes = activeSession and activeSession.recipes or {}
	local tier = activeSession and activeSession.tier or 1
	local ingredientSlotCount = Config.IngredientSlotsByTier[tier] or Config.IngredientSlotsByTier[1]

	-- Recipe filters: one per tier that has recipes here
	local filterKeys, hasFilter = {}, {}
	for _, recipe in pairs(recipes) do
		local key = Recipes.GetRequiredTier(recipe)
		if not hasFilter[key] then
			hasFilter[key] = true
			table.insert(filterKeys, key)
		end
	end
	table.sort(filterKeys)

	local shownRecipes = recipes
	if activeFilter ~= nil then
		shownRecipes = {}
		for recipeId, recipe in pairs(recipes) do
			if Recipes.GetRequiredTier(recipe) == activeFilter then
				shownRecipes[recipeId] = recipe
			end
		end
	end

	-- Selecting a filter replaces the previous one; clicking the selected one clears it
	local function onToggleFilter(key)
		setActiveFilter(activeFilter ~= key and key or nil)
	end

	local ingredientRowRef = hooks.useValue(Roact.createRef())
	local fuelRowRef = hooks.useValue(Roact.createRef())

	-- Drop zones: the ingredient row (ignored while crafting, the item stays in the inventory)
	-- and the fuel row (always open: fuel waits in the Furnace for the next smelt)
	hooks.useEffect(function()
		local ingredientRow = ingredientRowRef.value:getValue()
		local fuelRow = fuelRowRef.value:getValue()
		local InventoryController = Knit.GetController("InventoryController")
		if not InventoryController or not ingredientRow or not fuelRow then return end

		local onDrop = isCrafting and function() end or onIngredientDrop
		local cleanupIngredients = InventoryController:RegisterDropZone("furnace_input", "craft_pool", ingredientRow, onDrop)
		local cleanupFuel = InventoryController:RegisterDropZone("furnace_fuel", "craft_pool", fuelRow, onFuelDrop)
		return function()
			cleanupIngredients()
			cleanupFuel()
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

	-- Auto-match recipe from the pool's ingredients (prefer clicked recipe)
	local matchedRecipe, maxCraftCount = RecipeMatcher.MatchRecipe(pool, recipes, selectedRecipeId)
	local actualCraftCount = matchedRecipe and maxCraftCount or 1

	-- Fuel the matched craft burns, and what the fuel slot gives
	local matchedFuelInput = getFuelInput(matchedRecipe)
	local fuelNeeded = matchedFuelInput and matchedFuelInput.quantity * actualCraftCount or 0
	local fuelUnits = matchedFuelInput and PoolFill.GetStationFuelUnits(stationFuel, matchedFuelInput.fuelTier) or 0
	local hasEnoughFuel = fuelUnits >= fuelNeeded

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
		-- Items already put in the input slots are still the player's
		for _, entry in ipairs(pool) do
			if entry.itemName == itemName then
				total = total + entry.quantity
			end
		end
		return total
	end

	local function onRecipeSelect(recipeId)
		local recipe = recipes[recipeId]
		if not recipe or isCrafting then return end
		local fuelInput = getFuelInput(recipe)

		-- Clicking the recipe the pool already matches adds one more set (ingredients + fuel).
		-- Any other click keeps what the pool has for this recipe, puts the rest back and fills
		-- the missing ingredients.
		local sets
		if matchedRecipe ~= nil and matchedRecipe.id == recipeId then
			sets = actualCraftCount + 1
			if sets > Config.MaxCraftCount or not PoolFill.CanFill(recipe, sets) then return end
			if fuelInput and not PoolFill.CanFuel(fuelInput.fuelTier, fuelInput.quantity * sets, stationFuel) then
				return
			end
		else
			sets = PoolFill.GetSetsToFill(recipe)
		end

		setSelectedRecipeId(recipeId)
		PoolFill.Arrange(recipe, sets)

		-- Top up the fuel slot from the inventory (after the ingredients: Coal for Steel)
		if fuelInput then
			local fuelItemName, quantity = PoolFill.PlanFuel(fuelInput.fuelTier, fuelInput.quantity * sets, stationFuel)
			local CraftingController = Knit.GetController("CraftingController")
			if fuelItemName and CraftingController then
				CraftingController:AddFuel(fuelItemName, quantity)
			end
		end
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
			-- The fuel burns from the fuel slot; the controller empties the pool once the server answered
			CraftingController:CraftItem(matchedRecipe.id, actualCraftCount)
			setSelectedRecipeId(nil)
		end
	end

	-- Removing one ingredient leaves the others; it reappears in the inventory (Inventory sync)
	local function makeCloseHandler(itemName)
		return function()
			Store:dispatch(CraftingPoolActions.removeFromCraftingPool(itemName))
		end
	end

	local function onRemoveFuel()
		local CraftingController = Knit.GetController("CraftingController")
		if CraftingController then
			CraftingController:RemoveFuel()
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

	-- Builds one input slot: the entry's item (with a remove button unless locked), or an empty slot
	local function createInputSlot(name, entry, layoutOrder, placeholderText, locked, onRemove)
		local children = {
			UIAspectRatioConstraint = Roact.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1,
			}),
		}

		if entry then
			local itemConfig = ItemData.GetItem(entry.itemName)
			local displayName = itemConfig and (itemConfig.displayName or itemConfig.name) or entry.itemName

			children.Slot = Roact.createElement(ItemSlot, {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Image = Images[entry.itemName] or "",
				ItemName = displayName,
				Quantity = entry.quantity,
				OnHoverStart = onHoverStart,
				OnHoverEnd = onHoverEnd,
				ZIndex = 12,
			})
			children.RemoveButton = not locked and Roact.createElement(CloseButton, {
				Position = UDim2.fromScale(0.95, 0.05),
				AnchorPoint = Vector2.new(1, 0),
				Size = UDim2.fromScale(0.3, 0.3),
				ZIndex = 17,
				OnClick = onRemove or makeCloseHandler(entry.itemName),
			}) or nil
		else
			children.Slot = Roact.createElement(ItemSlot, {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				ZIndex = 12,
			})
			children.Placeholder = placeholderText and Roact.createElement("TextLabel", {
				Size = Config.PlaceholderSize,
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = placeholderText,
				TextScaled = true,
				TextTransparency = Config.PlaceholderTransparency,
				ZIndex = 14,
			}) or nil
		end

		return Roact.createElement("Frame", {
			Name = name,
			Size = Config.InputSlotSize,
			BackgroundTransparency = 1,
			ZIndex = 12,
			LayoutOrder = layoutOrder,
		}, children)
	end

	-- While crafting: the ingredients left to process (locked); otherwise the pool
	local ingredients = {}
	if isCrafting then
		ingredients = StationCraft.GetRemainingIngredients(stationState)
	else
		for _, itemName in ipairs(aggregatedOrder) do
			table.insert(ingredients, { itemName = itemName, quantity = aggregated[itemName] })
		end
	end

	-- Ingredient row (top): one slot per ingredient the station tier allows
	local ingredientRowChildren = {
		UIListLayout = Roact.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = Config.InputAreaPadding,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	}
	-- Never hide a pool item: extra ingredients get their own slot until recipes are tier-gated
	for index = 1, math.max(ingredientSlotCount, #ingredients) do
		ingredientRowChildren["IngredientSlot" .. index] = createInputSlot(
			"IngredientSlot" .. index, ingredients[index], index, nil, isCrafting
		)
	end

	-- Fuel row (bottom): the station's fuel slot, one fuel type, never locked
	local fuelRowChildren = {
		UIListLayout = Roact.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		FuelSlot = createInputSlot("FuelSlot", stationFuel, 1, Config.FuelPlaceholderText, false, onRemoveFuel),
	}

	-- Input area: ingredient row on top, fuel slot underneath
	local inputArea = Roact.createElement("Frame", {
		Name = "InputArea",
		Size = Config.InputAreaSize,
		BackgroundTransparency = 1,
		ZIndex = 12,
		LayoutOrder = 1,
	}, {
		UIListLayout = Roact.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = Config.InputAreaPadding,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		IngredientRow = Roact.createElement("Frame", {
			Size = Config.InputRowSize,
			BackgroundTransparency = 1,
			ZIndex = 12,
			LayoutOrder = 1,
			[Roact.Ref] = ingredientRowRef.value,
		}, ingredientRowChildren),
		FuelRow = Roact.createElement("Frame", {
			Size = Config.InputRowSize,
			BackgroundTransparency = 1,
			ZIndex = 12,
			LayoutOrder = 2,
			[Roact.Ref] = fuelRowRef.value,
		}, fuelRowChildren),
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
		InputArea = inputArea,
	}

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
	-- preview of what the pool would smelt
	local storedOutput = stationState and stationState.output
	local shownOutput = storedOutput
	if not shownOutput and not isCrafting and matchedRecipe then
		local recipeOutput = matchedRecipe.outputs[1]
		shownOutput = { itemName = recipeOutput.itemName, quantity = recipeOutput.quantity * actualCraftCount }
	end
	local outputConfig = shownOutput and ItemData.GetItem(shownOutput.itemName)

	craftingAreaChildren.OutputSlot = Roact.createElement("Frame", {
		Name = "OutputSlot",
		Size = Config.OutputSlotSize,
		BackgroundTransparency = 1,
		ZIndex = 12,
		LayoutOrder = 4,
		[Roact.Ref] = TutorialTargets.Ref("FurnaceOutputSlot"),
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

	local function createStationButton(text, color, onClick)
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

	-- Smelt button (a new craft needs the output slot empty or holding the same result),
	-- Cancel button while crafting
	if isCrafting then
		topPanelChildren.CancelButton = createStationButton(Config.CancelButtonText, Config.CancelButtonColor, onCancel)
	elseif matchedRecipe and #pool > 0 and hasEnoughFuel and StationCraft.CanStart(stationState, matchedRecipe) then
		topPanelChildren.CraftButton = createStationButton(Config.CraftButtonText, Config.CraftButtonColor, onCraft)
	end

	-- Craft status: "3/10 · 4:12"; before a smelt the matched craft's fuel when it lacks some ("🔥 2/8")
	local statusText, statusColor = nil, Config.StatusTextColor
	if isCrafting then
		statusText = StationCraft.GetStatusText(stationState)
	elseif matchedRecipe and not hasEnoughFuel then
		statusText = string.format(Config.MissingFuelStatus, fuelUnits, fuelNeeded)
		statusColor = Config.ErrorColor
	end

	topPanelChildren.CraftStatus = statusText and Roact.createElement("TextLabel", {
		Size = Config.StatusSize,
		Position = Config.StatusPosition,
		AnchorPoint = Config.StatusAnchorPoint,
		BackgroundTransparency = 1,
		Text = statusText,
		TextColor3 = statusColor,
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
		FurnacePanel = Roact.createElement(PanelFrame, {
			Name = "FurnacePanel",
			AnchorPoint = Config.PanelAnchorPoint,
			Position = Config.PanelPosition,
			Size = Config.PanelSize,
			AspectRatio = Config.PanelAspectRatio,
			Title = "Recipes",
			ZIndex = 11,
		}, {
			RecipeFilter = Roact.createElement(RecipeFilter, {
				Size = Config.RecipeFilterSize,
				Position = Config.RecipeFilterPosition,
				Filters = filterKeys,
				Active = activeFilter,
				OnToggle = onToggleFilter,
				ZIndex = 12,
			}),
			RecipeList = Roact.createElement(RecipeList, {
				Size = Config.RecipeListSize,
				Position = Config.RecipeListPosition,
				Recipes = shownRecipes,
				OnRecipeSelect = onRecipeSelect,
				OnRemove = nil,
				SelectedRecipeId = matchedRecipe and matchedRecipe.id or nil,
				CountItem = countItem,
				StationFuel = stationFuel,
				ZIndex = 12,
			}),
		}),

		FurnaceTopPanel = Roact.createElement(TopPanelFrame, {
			Name = "FurnaceTopPanel",
			AnchorPoint = Config.TopPanelAnchorPoint,
			Position = Config.TopPanelPosition,
			Size = Config.TopPanelSize,
			ZIndex = 11,
		}, topPanelChildren),
	})
end

FurnaceApplication = RoactHooks.new(Roact)(FurnaceApplication)
return FurnaceApplication
