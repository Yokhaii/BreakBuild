--[=[
	RotateButton Component
	Touch devices only: while a blueprint / structure is being placed (UIReducer.IsPlacingBlueprint),
	a round button just left of the jump button turns the preview 90 degrees
	(BlueprintPlacementController:RotatePlacement). Desktop uses R (ControlHints).
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

local Roact = require(ReplicatedStorage.Packages.Roact)
local RoactHooks = require(ReplicatedStorage.Packages.Hooks)
local RoduxHooks = require(ReplicatedStorage.Packages.Roduxhooks)
local Knit = require(ReplicatedStorage.Packages.Knit)

local Components = StarterPlayer.StarterPlayerScripts.Client.Roact.Components
local StudBackground = require(Components.Global.StudBackground)
local FancyText = require(Components.Global.FancyText)

local Config = require(script.Config)

local Camera = workspace.CurrentCamera

-- Size and position (bottom right offsets) from the jump button layout for this screen
local function computeLayout()
	local viewportSize = Camera.ViewportSize
	local isSmallScreen = math.min(viewportSize.X, viewportSize.Y) <= Config.SmallScreenMaxAxis
	local jumpSize = isSmallScreen and Config.JumpSizeSmall or Config.JumpSizeLarge

	-- Jump button: left edge jumpSize * 1.5 - 10 from the right, bottom edge 20 (small) or
	-- jumpSize * 0.75 (large) from the bottom
	local jumpLeft = jumpSize * 1.5 - 10
	local jumpCenterFromBottom = isSmallScreen and jumpSize / 2 + 20 or jumpSize * 1.25

	local size = math.round(jumpSize * Config.SizeRatio)
	return {
		Size = UDim2.fromOffset(size, size),
		Position = UDim2.new(1, -(jumpLeft + Config.Gap), 1, -jumpCenterFromBottom),
	}
end

local function RotateButton(props, hooks)
	local isHovered, setIsHovered = hooks.useState(false)
	local layout, setLayout = hooks.useState(computeLayout())

	local uiState = RoduxHooks.useSelector(hooks, function(state)
		return state.UIReducer
	end)
	local backpackOpen = RoduxHooks.useSelector(hooks, function(state)
		return state.InventoryReducer.BackpackOpen
	end)

	hooks.useEffect(function()
		local connection = Camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			setLayout(computeLayout())
		end)
		return function()
			connection:Disconnect()
		end
	end, {})

	local handleClick = hooks.useCallback(function()
		Knit.GetController("BlueprintPlacementController"):RotatePlacement()
	end, {})

	local isVisible = UserInputService.TouchEnabled
		and uiState.IsPlacingBlueprint
		and uiState.CurrentFrame == "HUD"
		and not backpackOpen

	local zIndex = props.ZIndex or Config.ZIndex
	local backgroundColor = isHovered and Config.HoverColor or Config.DefaultColor

	return Roact.createElement("TextButton", {
		Name = "RotateButton",
		Size = layout.Size,
		Position = layout.Position,
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Visible = isVisible,
		ZIndex = zIndex,
		[Roact.Event.Activated] = handleClick,
		[Roact.Event.MouseEnter] = function()
			setIsHovered(true)
		end,
		[Roact.Event.MouseLeave] = function()
			setIsHovered(false)
		end,
	}, {
		Background = Roact.createElement(StudBackground, {
			ZIndex = zIndex,
			BackgroundColor = backgroundColor,
			ImageTransparency = Config.StudImageTransparency,
			CornerRadius = Config.CornerRadius,
			StrokeColor = Config.StrokeColor,
			StrokeThickness = Config.StrokeThickness,
			StrokeTransparency = Config.StrokeTransparency,
		}),

		Icon = Roact.createElement("TextLabel", {
			Name = "Icon",
			Size = Config.IconSize,
			Position = Config.IconPosition,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = Config.Icon,
			TextColor3 = Config.TextColor,
			TextScaled = true,
			FontFace = Config.Font,
			ZIndex = zIndex + 1,
		}, {
			UIStroke = Roact.createElement("UIStroke", {
				Color = Config.TextStrokeColor,
				Thickness = Config.TextStrokeThickness,
			}),
		}),

		Label = Roact.createElement(FancyText, {
			Text = Config.Text,
			Size = Config.TextSize,
			Position = Config.TextPosition,
			AnchorPoint = Vector2.new(0.5, 0.5),
			TextColor3 = Config.TextColor,
			ZIndex = zIndex + 1,
		}),
	})
end

RotateButton = RoactHooks.new(Roact)(RotateButton)
return RotateButton
