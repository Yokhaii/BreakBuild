--[=[
	Workbench Application
	Pool-based drag-and-drop crafting system.
	Players drag items into the pool slots (2 at Tier 1, 3 from Tier 2, Config.IngredientSlotsByTier),
	recipe auto-matches. The recipe list only has the recipes the station tier allows.
	Recipe cards fill the pool around what is already in it: matching items stay, the others go
	back to the inventory, missing ones are taken (PoolFill.Arrange). Clicking the recipe the pool
	already matches adds one more set. Removing one item leaves the others.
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
local Recipes = require(ReplicatedStorage.Shared.Data.Recipes)

local Store = require(Client.Rodux.Store)
local CraftingPoolActions = require(Client.Rodux.Actions.CraftingPoolActions)

local RecipeList = require(script.Components.RecipeList)
local RecipeFilter = require(Components.Crafting.RecipeFilter)

local Config = require(script.Config)

-- Filter button a recipe belongs to: "Default" for the backpack recipes, else its tier
local function getFilterKey(recipe)
	if recipe.stationType == "Inventory" then
		return "Default"
	end
	return Recipes.GetRequiredTier(recipe)
end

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
	local activeFilter, setActiveFilter = hooks.useState(nil) -- one filter key at a time, nil = all recipes
	local craftProgress, setCraftProgress = hooks.useState(0)

	local activeSession = craftingState.ActiveSession
	-- This station's craft and output slot (each station crafts on its own)
	local stationState = activeSession and craftingState.StationStates[activeSession.blueprintId]
	local isCrafting = stationState ~= nil and stationState.craft ~= nil
	local recipes = activeSession and activeSession.recipes or {}
	local tier = activeSession and activeSession.tier or 1

	-- Recipe filters: Default, then one per tier that has recipes here
	local filterKeys, hasFilter = {}, {}
	for _, recipe in pairs(recipes) do
		local key = getFilterKey(recipe)
		if not hasFilter[key] then
			hasFilter[key] = true
			table.insert(filterKeys, key)
		end
	end
	table.sort(filterKeys, function(a, b)
		if a == "Default" or b == "Default" then
			return a == "Default" and b ~= "Default"
		end
		return a < b
	end)

	local shownRecipes = recipes
	if activeFilter ~= nil then
		shownRecipes = {}
		for recipeId, recipe in pairs(recipes) do
			if getFilterKey(recipe) == activeFilter then
				shownRecipes[recipeId] = recipe
			end
		end
	end

	-- Selecting a filter replaces the previous one; clicking the selected one clears it
	local function onToggleFilter(key)
		setActiveFilter(activeFilter ~= key and key or nil)
	end

	-- Slot contents: the ingredients left to process while crafting (locked), otherwise the pool
	local slotEntries = {}
	if isCrafting then
		slotEntries = StationCraft.GetRemainingIngredients(stationState)
	else
		local aggregatedPool = {}
		for _, entry in ipairs(pool) do
			if aggregatedPool[entry.itemName] then
				aggregatedPool[entry.itemName].quantity += entry.quantity
			else
				aggregatedPool[entry.itemName] = { itemName = entry.itemName, quantity = entry.quantity }
				table.insert(slotEntries, aggregatedPool[entry.itemName])
			end
		end
	end

	-- One slot per ingredient the tier allows; never hide a pool item
	local slotCount = math.min(
		math.max(Config.IngredientSlotsByTier[tier] or Config.IngredientSlotsByTier[1], #slotEntries),
		Config.MaxInputSlots
	)

	local slotRefs = hooks.useValue(nil)
	if not slotRefs.value then
		slotRefs.value = {}
		for index = 1, Config.MaxInputSlots do
			slotRefs.value[index] = Roact.createRef()
		end
	end

	-- Register drop zones. While crafting, drops are ignored (the item stays in the inventory).
	hooks.useEffect(function()
		local InventoryController = Knit.GetController("InventoryController")
		if not InventoryController then return end

		local ignoreDrop = isCrafting and function() end or nil
		local cleanups = {}
		for index = 1, slotCount do
			local frame = slotRefs.value[index]:getValue()
			if frame then
				table.insert(cleanups, InventoryController:RegisterDropZone("workbench_slot" .. index, "craft_pool", frame, ignoreDrop))
			end
		end

		return function()
			for _, cleanup in ipairs(cleanups) do
				cleanup()
			end
		end
	end, { isCrafting, slotCount })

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

		-- Clicking the recipe the pool already matches adds one more set. Any other click keeps
		-- what the pool has for this recipe, puts the rest back and takes the missing ingredients.
		local sets
		if matchedRecipe ~= nil and matchedRecipe.id == recipeId then
			sets = actualCraftCount + 1
			if sets > Config.MaxCraftCount or not PoolFill.CanFill(recipe, sets) then return end
		else
			sets = PoolFill.GetSetsToFill(recipe)
		end

		setSelectedRecipeId(recipeId)
		PoolFill.Arrange(recipe, sets)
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
		Text = tier > 1 and string.format(Config.TierTitleFormat, Config.TitleText, tier) or Config.TitleText,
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

	local function createInputSlot(index)
		local entry = slotEntries[index]
		local children = {
			DropZoneOverlay = Roact.createElement("Frame", {
				Name = "DropZoneOverlay",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 15,
				[Roact.Ref] = slotRefs.value[index],
			}),
			UIAspectRatioConstraint = Roact.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1,
			}),
		}

		if entry then
			local itemConfig = ItemData.GetItem(entry.itemName)
			children.Slot = Roact.createElement(ItemSlot, {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Image = Images[entry.itemName] or "",
				ItemName = itemConfig and (itemConfig.displayName or itemConfig.name) or entry.itemName,
				Quantity = entry.quantity,
				OnHoverStart = onHoverStart,
				OnHoverEnd = onHoverEnd,
				ZIndex = 12,
			})
			children.RemoveButton = not isCrafting and Roact.createElement(CloseButton, {
				Position = UDim2.fromScale(0.95, 0.05),
				AnchorPoint = Vector2.new(1, 0),
				Size = UDim2.fromScale(0.3, 0.3),
				ZIndex = 17,
				OnClick = makeCloseHandler(entry.itemName),
			}) or nil
		else
			children.Slot = Roact.createElement(ItemSlot, {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				ZIndex = 12,
			})
		end

		return Roact.createElement("Frame", {
			Name = "InputSlotContainer" .. index,
			Size = Config.SlotSize,
			BackgroundTransparency = 1,
			ZIndex = 12,
			LayoutOrder = index,
		}, children)
	end

	for index = 1, slotCount do
		craftingAreaChildren["InputSlot" .. index] = createInputSlot(index)
	end

	craftingAreaChildren.Arrow = Roact.createElement("TextLabel", {
		Size = Config.ArrowSize,
		BackgroundTransparency = 1,
		Text = Config.ArrowText,
		TextColor3 = Config.ArrowColor,
		TextScaled = true,
		FontFace = Config.ArrowFont,
		LayoutOrder = Config.MaxInputSlots + 1,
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
		LayoutOrder = Config.MaxInputSlots + 2,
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
