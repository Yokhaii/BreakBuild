--[=[
	Blueprint Application
	Three-panel layout:
	  Left  — PanelFrame with scrollable blueprint list
	  Center — transparent viewport showing the selected blueprint model + TopPanelFrame title + GET button
	  Right — PanelFrame "Details": description of the selected blueprint, then its recipes
	          (or its possible finds for passive blueprints)
]=]

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

-- Modules
local Roact = require(ReplicatedStorage.Packages.Roact)
local RoactHooks = require(ReplicatedStorage.Packages.Hooks)
local RoduxHooks = require(ReplicatedStorage.Packages.Roduxhooks)
local Knit = require(ReplicatedStorage.Packages.Knit)

-- Directories
local Client = StarterPlayer.StarterPlayerScripts.Client
local Components = Client.Roact.Components
local TutorialTargets = require(Client.Modules.TutorialTargets)

-- Components
local PanelFrame = require(Components.Frames.PanelFrame)
local TopPanelFrame = require(Components.Frames.TopPanelFrame)
local FancyText = require(Components.Global.FancyText)
local CloseButton = require(Components.Global.CloseButton)
local DarkOverlay = require(Components.Global.DarkOverlay)

local BlueprintList = require(script.Components.BlueprintList)
local BlueprintViewport = require(script.Components.BlueprintViewport)
local GetButton = require(script.Components.GetButton)
local BlueprintDetails = require(script.Components.BlueprintDetails)

-- Data
local Recipes = require(ReplicatedStorage.Shared.Data.Recipes)
local Blueprints = require(ReplicatedStorage.Shared.Data.Blueprints)

-- Actions
local UIActions = require(Client.Rodux.Actions.UIActions)

local Config = require(script.Config)

local function BlueprintApplication(_, hooks)
	local currentFrame = RoduxHooks.useSelector(hooks, function(state)
		return state.UIReducer.CurrentFrame
	end)

	local blueprints = RoduxHooks.useSelector(hooks, function(state)
		return state.BlueprintReducer.AvailableBlueprints
	end)

	local dispatch = RoduxHooks.useDispatch(hooks)

	local isVisible = currentFrame == "Blueprint"

	local selectedBlueprint, setSelectedBlueprint = hooks.useState(nil)
	local isDraggingViewport, setIsDraggingViewport = hooks.useState(false)

	local function onClose()
		setSelectedBlueprint(nil)
		dispatch(UIActions.setCurrentFrame("HUD"))
	end

	local function onBlueprintClick(blueprintData)
		setSelectedBlueprint(blueprintData)
	end

	local function onGetClick()
		if not selectedBlueprint then
			return
		end

		local blueprintType = selectedBlueprint.Name
		local BlueprintService = Knit.GetService("BlueprintService")
		BlueprintService:GetBlueprintItem(blueprintType)
			:andThen(function(success, reason)
				if success then
					print("Blueprint item added to inventory:", blueprintType .. "Blueprint")
				else
					Knit.GetController("TextNotificationController"):Show(reason or "Can't get this blueprint", Color3.fromRGB(255, 80, 80))
				end
			end)
			:catch(function(err)
				warn("Error adding blueprint item:", err)
			end)
		setSelectedBlueprint(nil)
		dispatch(UIActions.setCurrentFrame("HUD"))
	end

	-- Resolve the completed 3D model from ReplicatedStorage
	local completedModel = nil
	local stationRecipes = {}
	local passiveLoot = nil
	if selectedBlueprint then
		local completedFolder = ReplicatedStorage:FindFirstChild("Assets")
			and ReplicatedStorage.Assets:FindFirstChild("CompletedBlueprints")
		if completedFolder then
			completedModel = completedFolder:FindFirstChild(selectedBlueprint.Name)
		end
		stationRecipes = Recipes.GetRecipesForStation(selectedBlueprint.Name)
		local definition = Blueprints.GetDefinition(selectedBlueprint.Name)
		passiveLoot = definition and definition.passive and definition.passive.loot
	end

	if not isVisible then
		return Roact.createElement("Frame", { Visible = false, Size = UDim2.fromScale(0, 0), BackgroundTransparency = 1 })
	end

	-- The three panels are positioned relative to the backpack frame (same parent coordinate space).
	-- We use the same anchor strategy as Furnace: positioned relative to the InventoryFrame.
	-- Wrap everything in a full-screen transparent frame so positions are screen-relative.
	return Roact.createElement(DarkOverlay, {
		Name = "BlueprintOverlay",
		ZIndex = 10,
		OnClose = not isDraggingViewport and onClose or nil,
	}, {
		-- Left panel: blueprint list
		LeftPanel = Roact.createElement(PanelFrame, {
			Name = "BlueprintListPanel",
			AnchorPoint = Config.LeftPanelAnchorPoint,
			Position = Config.LeftPanelPosition,
			Size = Config.LeftPanelSize,
			AspectRatio = Config.LeftPanelAspectRatio,
			Title = "Blueprints",
			ZIndex = 12,
		}, {
			BlueprintList = Roact.createElement(BlueprintList, {
				Size = UDim2.fromScale(1, 1),
				Blueprints = blueprints,
				SelectedBlueprintId = selectedBlueprint and selectedBlueprint.Id or nil,
				OnBlueprintClick = onBlueprintClick,
				ZIndex = 13,
			}),
		}),

		-- Center title panel — centered horizontally near the top
		TitlePanel = Roact.createElement(TopPanelFrame, {
			Name = "BlueprintTitlePanel",
			AnchorPoint = Config.TitlePanelAnchorPoint,
			Position = Config.TitlePanelPosition,
			Size = Config.TitlePanelSize,
			ZIndex = 12,
		}, {
			Title = Roact.createElement(FancyText, {
				Text = selectedBlueprint and selectedBlueprint.DisplayName or "Select a Blueprint",
				Size = Config.TitleSize,
				Position = Config.TitlePosition,
				AnchorPoint = Config.TitleAnchorPoint,
				TextScaled = true,
				ZIndex = Config.TitleZIndex,
			}),

			CloseButton = Roact.createElement(CloseButton, {
				Position = Config.CloseBtnPosition,
				AnchorPoint = Config.CloseBtnAnchorPoint,
				Size = Config.CloseBtnSize,
				OnClick = onClose,
				ZIndex = Config.TitleZIndex,
			}),
		}),

		-- Center viewport — no background, just the 3D model
		Viewport = selectedBlueprint and Roact.createElement(BlueprintViewport, {
			Model = completedModel,
			Size = Config.ViewportSize,
			Position = Config.ViewportPosition,
			AnchorPoint = Config.ViewportAnchorPoint,
			ZIndex = 11,
			OnDragStart = function()
				setIsDraggingViewport(true)
			end,
			OnDragEnd = function()
				setIsDraggingViewport(false)
			end,
		}) or nil,

		-- GET button — below the viewport, grants the selected blueprint
		GetButton = selectedBlueprint and Roact.createElement(GetButton, {
			Size = Config.GetButtonSize,
			Position = Config.GetButtonPosition,
			AnchorPoint = Config.GetButtonAnchorPoint,
			OnClick = onGetClick,
			TargetRef = TutorialTargets.Ref("BlueprintGetButton_" .. selectedBlueprint.Name),
			ZIndex = 12,
		}) or nil,

		-- Right panel: description + craftable recipes (or passive loot) for this blueprint
		RightPanel = selectedBlueprint and Roact.createElement(PanelFrame, {
			Name = "BlueprintDetailsPanel",
			AnchorPoint = Config.RightPanelAnchorPoint,
			Position = Config.RightPanelPosition,
			Size = Config.RightPanelSize,
			AspectRatio = Config.RightPanelAspectRatio,
			Title = "Details",
			ZIndex = 12,
		}, {
			BlueprintDetails = Roact.createElement(BlueprintDetails, {
				Size = UDim2.fromScale(1, 1),
				Description = selectedBlueprint.Description,
				Recipes = stationRecipes,
				Loot = passiveLoot,
				ZIndex = 13,
			}),
		}) or nil,
	})
end

BlueprintApplication = RoactHooks.new(Roact)(BlueprintApplication)
return BlueprintApplication
