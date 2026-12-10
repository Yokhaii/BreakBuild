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
	Tier 3+ (ElectricityConfig): an Electricity slot set apart on the left of the input slots shows
	the station charge (drop Electricity on it, or on the input slots), with the boost switch next
	to it. Electric recipes (needCharge) need the charge; with the switch ON the others are boosted.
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

local ElectricityConfig = require(ReplicatedStorage.Shared.Config.ElectricityConfig)

local Store = require(Client.Rodux.Store)
local CraftingPoolActions = require(Client.Rodux.Actions.CraftingPoolActions)
local InventoryActions = require(Client.Rodux.Actions.InventoryActions)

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

local function showError(message)
	local TextNotificationController = Knit.GetController("TextNotificationController")
	if TextNotificationController then
		TextNotificationController:Show(message, Config.ErrorColor)
	end
end

-- Drop on the Electricity slot: the stack charges the station (only what fits is taken)
local function onChargeDrop(item)
	if not item then return end
	if item.itemName ~= ElectricityConfig.ItemName then
		showError(Config.NotElectricityMessage)
		return
	end

	local CraftingController = Knit.GetController("CraftingController")
	if CraftingController then
		CraftingController:AddCharge(item.quantity)
	end
end

-- Drop on an input slot of a Tier 3+ Workbench: Electricity charges the station, the rest goes in the pool
local function onElectricInputDrop(item, fromIdx)
	if not item or not fromIdx then return end
	if item.itemName == ElectricityConfig.ItemName then
		onChargeDrop(item)
		return
	end

	Store:dispatch(CraftingPoolActions.addToCraftingPool(item.itemName, item.quantity, item.id, fromIdx))
	Store:dispatch(InventoryActions.removeGridSlot(fromIdx))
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
	local isElectric = tier >= ElectricityConfig.MinStationTier
	local charge = stationState and stationState.charge or 0
	local boostOn = stationState ~= nil and stationState.boost == true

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

	local chargeSlotRef = hooks.useValue(Roact.createRef())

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

		local onDrop = nil
		if isCrafting then
			onDrop = function() end
		elseif isElectric then
			onDrop = onElectricInputDrop
		end
		local cleanups = {}
		for index = 1, slotCount do
			local frame = slotRefs.value[index]:getValue()
			if frame then
				table.insert(cleanups, InventoryController:RegisterDropZone("workbench_slot" .. index, "craft_pool", frame, onDrop))
			end
		end

		-- The Electricity slot stays open while crafting: charge waits in the station
		local chargeFrame = isElectric and chargeSlotRef.value:getValue()
		if chargeFrame then
			table.insert(cleanups, InventoryController:RegisterDropZone("workbench_charge", "craft_pool", chargeFrame, onChargeDrop))
		end

		return function()
			for _, cleanup in ipairs(cleanups) do
				cleanup()
			end
		end
	end, { isCrafting, slotCount, isElectric })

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

	local function onToggleBoost()
		local CraftingController = Knit.GetController("CraftingController")
		if CraftingController then
			CraftingController:SetBoost(not boostOn)
		end
	end

	-- Charge of the matched craft: electric recipes only craft what the charge covers, the
	-- boost switch boosts what it covers
	local chargeCost = matchedRecipe and Recipes.GetChargeCost(matchedRecipe) or 0
	local coveredCount = chargeCost > 0 and math.min(actualCraftCount, math.floor(charge / chargeCost)) or 0
	local needsCharge = matchedRecipe ~= nil and Recipes.NeedsCharge(matchedRecipe)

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

	-- Build crafting area. Tier 3+: smaller slots, row on the left, so the Electricity group and the
	-- output slot stay clear of the Craft button
	local slotSize = isElectric and Config.ElectricSlotSize or Config.SlotSize
	local craftingAreaChildren = {
		UIListLayout = Roact.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = Config.CraftingAreaPadding,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = isElectric and Enum.HorizontalAlignment.Left or Enum.HorizontalAlignment.Center,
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
			Size = slotSize,
			BackgroundTransparency = 1,
			ZIndex = 12,
			LayoutOrder = index,
		}, children)
	end

	-- Tier 3+: charge %, battery, Electricity slot and boost switch, set apart on the left of the
	-- input slots
	if isElectric then
		local electricityConfig = ItemData.GetItem(ElectricityConfig.ItemName)
		local chargeRatio = math.clamp(charge / ElectricityConfig.MaxCharge, 0, 1)
		local batteryColor = Config.BatteryLowColor
		if chargeRatio > Config.BatteryHighThreshold then
			batteryColor = Config.BatteryHighColor
		elseif chargeRatio > Config.BatteryLowThreshold then
			batteryColor = Config.BatteryMidColor
		end

		craftingAreaChildren.ElectricityArea = Roact.createElement("Frame", {
			Name = "ElectricityArea",
			Size = Config.ElectricityAreaSize,
			BackgroundTransparency = 1,
			ZIndex = 12,
			LayoutOrder = -2,
		}, {
			UIListLayout = Roact.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = Config.ElectricityAreaPadding,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
			}),
			ChargeText = Roact.createElement("TextLabel", {
				Size = Config.ChargeTextSize,
				BackgroundTransparency = 1,
				Text = string.format(Config.ChargeTextFormat, charge),
				TextColor3 = Config.ChargeTextColor,
				TextScaled = true,
				FontFace = Config.ChargeTextFont,
				TextXAlignment = Enum.TextXAlignment.Right,
				LayoutOrder = 1,
				ZIndex = 13,
			}, {
				UIStroke = Roact.createElement("UIStroke", {
					Color = Config.StatusStrokeColor,
					Thickness = Config.ChargeTextStrokeThickness,
				}),
			}),
			-- Phone-style battery: fills from the bottom with the charge
			Battery = Roact.createElement("Frame", {
				Name = "Battery",
				Size = Config.BatterySize,
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				ZIndex = 13,
			}, {
				UIAspectRatioConstraint = Roact.createElement("UIAspectRatioConstraint", {
					AspectRatio = Config.BatteryAspectRatio,
				}),
				Nub = Roact.createElement("Frame", {
					Size = Config.BatteryNubSize,
					Position = UDim2.fromScale(0.5, 0),
					AnchorPoint = Vector2.new(0.5, 0),
					BackgroundColor3 = Config.BatteryBodyColor,
					BorderSizePixel = 0,
					ZIndex = 13,
				}, {
					UICorner = Roact.createElement("UICorner", {
						CornerRadius = Config.BatteryNubCornerRadius,
					}),
				}),
				Body = Roact.createElement("Frame", {
					Size = Config.BatteryBodySize,
					Position = UDim2.fromScale(0.5, 1),
					AnchorPoint = Vector2.new(0.5, 1),
					BackgroundColor3 = Config.BatteryTrackColor,
					BorderSizePixel = 0,
					ZIndex = 13,
				}, {
					UICorner = Roact.createElement("UICorner", {
						CornerRadius = Config.BatteryCornerRadius,
					}),
					UIStroke = Roact.createElement("UIStroke", {
						Color = Config.BatteryBodyColor,
						Thickness = Config.BatteryStrokeThickness,
					}),
					UIPadding = Roact.createElement("UIPadding", {
						PaddingLeft = Config.BatteryPadding,
						PaddingRight = Config.BatteryPadding,
						PaddingTop = Config.BatteryPadding,
						PaddingBottom = Config.BatteryPadding,
					}),
					Fill = chargeRatio > 0 and Roact.createElement("Frame", {
						Size = UDim2.fromScale(1, chargeRatio),
						Position = UDim2.fromScale(0.5, 1),
						AnchorPoint = Vector2.new(0.5, 1),
						BackgroundColor3 = batteryColor,
						BorderSizePixel = 0,
						ZIndex = 14,
					}, {
						UICorner = Roact.createElement("UICorner", {
							CornerRadius = Config.BatteryFillCornerRadius,
						}),
					}) or nil,
				}),
			}),
			-- Electricity slot: drop Electricity here (small icon in its corner)
			ChargeSlot = Roact.createElement("Frame", {
				Name = "ChargeSlot",
				Size = Config.ChargeSlotSize,
				BackgroundTransparency = 1,
				LayoutOrder = 3,
				ZIndex = 12,
			}, {
				UIAspectRatioConstraint = Roact.createElement("UIAspectRatioConstraint", {
					AspectRatio = 1,
				}),
				Slot = Roact.createElement(ItemSlot, {
					Size = UDim2.fromScale(1, 1),
					ItemName = electricityConfig and electricityConfig.displayName or ElectricityConfig.ItemName,
					BackgroundColor = Config.ChargeSlotColor,
					OnHoverStart = onHoverStart,
					OnHoverEnd = onHoverEnd,
					ZIndex = 12,
				}),
				Icon = Roact.createElement("ImageLabel", {
					Size = Config.ChargeSlotIconSize,
					Position = Config.ChargeSlotIconPosition,
					BackgroundTransparency = 1,
					Image = Images[ElectricityConfig.ItemName] or "",
					ImageTransparency = Config.ChargeSlotIconTransparency,
					ZIndex = 14,
				}),
				DropZoneOverlay = Roact.createElement("Frame", {
					Name = "DropZoneOverlay",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 15,
					[Roact.Ref] = chargeSlotRef.value,
				}),
			}),
			-- Flick switch: knob up + lit = boost ON
			BoostSwitch = Roact.createElement("TextButton", {
				Name = "BoostSwitch",
				Size = Config.SwitchSize,
				BackgroundColor3 = Config.SwitchTrackColor,
				BorderSizePixel = 0,
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = 4,
				ZIndex = 13,
				[Roact.Event.MouseButton1Click] = onToggleBoost,
			}, {
				UIAspectRatioConstraint = Roact.createElement("UIAspectRatioConstraint", {
					AspectRatio = Config.SwitchAspectRatio,
				}),
				UICorner = Roact.createElement("UICorner", {
					CornerRadius = Config.SwitchCornerRadius,
				}),
				UIStroke = Roact.createElement("UIStroke", {
					Color = Config.SwitchStrokeColor,
					Thickness = Config.SwitchStrokeThickness,
				}),
				Knob = Roact.createElement("Frame", {
					Size = Config.SwitchKnobSize,
					Position = boostOn and Config.SwitchKnobOnPosition or Config.SwitchKnobOffPosition,
					AnchorPoint = Vector2.new(0.5, boostOn and 0 or 1),
					BackgroundColor3 = boostOn and Config.SwitchOnColor or Config.SwitchOffColor,
					BorderSizePixel = 0,
					ZIndex = 14,
				}, {
					UICorner = Roact.createElement("UICorner", {
						CornerRadius = Config.SwitchCornerRadius,
					}),
				}),
				Label = Roact.createElement("TextLabel", {
					Size = Config.SwitchLabelSize,
					Position = boostOn and Config.SwitchLabelOnPosition or Config.SwitchLabelOffPosition,
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = boostOn and Config.SwitchOnText or Config.SwitchOffText,
					TextColor3 = Config.SwitchLabelColor,
					TextScaled = true,
					FontFace = Config.SwitchLabelFont,
					ZIndex = 15,
				}),
			}),
		})
		craftingAreaChildren.ElectricityGap = Roact.createElement("Frame", {
			Size = Config.ElectricityGapSize,
			BackgroundTransparency = 1,
			LayoutOrder = -1,
		})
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
		Size = slotSize,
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
	elseif matchedRecipe and #pool > 0 and StationCraft.CanStart(stationState, matchedRecipe)
		and (not needsCharge or coveredCount > 0)
	then
		topPanelChildren.CraftButton = createStationButton(
			Config.CraftButtonText, Config.CraftButtonColor, onCraft,
			TutorialTargets.Ref("WorkbenchCraftButton_" .. matchedRecipe.id)
		)
	end

	-- Craft status: "3/10 · 4:12". Before crafting, the charge of the matched craft:
	-- "⚡ 20% / 30%" for an electric recipe, "⚡ Boost 4/5" with the switch ON
	local statusText, statusColor = nil, Config.StatusTextColor
	if isCrafting then
		statusText = StationCraft.GetStatusText(stationState)
	elseif matchedRecipe and #pool > 0 and needsCharge then
		statusText = string.format(Config.ChargeStatusFormat, charge, chargeCost * actualCraftCount)
		if coveredCount <= 0 then
			statusColor = Config.StatusMissingColor
		elseif coveredCount < actualCraftCount then
			statusColor = Config.StatusPartialColor
		end
	elseif matchedRecipe and #pool > 0 and isElectric and boostOn and matchedRecipe.stationType ~= "Inventory" then
		statusText = string.format(Config.BoostStatusFormat, coveredCount, actualCraftCount)
		if coveredCount < actualCraftCount then
			statusColor = Config.StatusPartialColor
		end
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
