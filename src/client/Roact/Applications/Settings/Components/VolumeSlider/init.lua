--[=[
	VolumeSlider Component
	One volume row of the Sound settings: label, draggable slider (0-100), value,
	and an optional ON/OFF toggle button (music).

	Props:
		Label       (string)
		Value       (number)     -- 0-100
		OnChange    (function(value))  -- called while dragging
		Dimmed      (boolean?)   -- grey fill (music turned off)
		ToggleOn    (boolean?)   -- shows the toggle button when not nil
		OnToggle    (function?)
		Size, LayoutOrder, ZIndex
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

local Roact = require(ReplicatedStorage.Packages.Roact)
local RoactHooks = require(ReplicatedStorage.Packages.Hooks)

local Components = StarterPlayer.StarterPlayerScripts.Client.Roact.Components
local StudBackground = require(Components.Global.StudBackground)
local FancyText = require(Components.Global.FancyText)
local ObjectiveButton = require(Components.Objectives.ObjectiveButton)

local Config = require(script.Config)

local function isPointerInput(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isPointerMove(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

local function VolumeSlider(props, hooks)
	local baseZIndex = props.ZIndex or 1
	local value = math.clamp(props.Value or 0, 0, 100)
	local hasToggle = props.ToggleOn ~= nil

	local trackRef = hooks.useValue(Roact.createRef())
	local dragInput = hooks.useValue(nil) -- input that started the drag
	local onChange = hooks.useValue(nil)
	onChange.value = props.OnChange

	local function updateFromX(x: number)
		local track = trackRef.value:getValue()
		if not track or track.AbsoluteSize.X <= 0 or not onChange.value then return end
		local alpha = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		onChange.value(alpha * 100)
	end

	hooks.useEffect(function()
		local changedConnection = UserInputService.InputChanged:Connect(function(input)
			local dragging = dragInput.value
			if not dragging or not isPointerMove(input) then return end
			if dragging.UserInputType == Enum.UserInputType.Touch and input ~= dragging then return end
			updateFromX(input.Position.X)
		end)

		local endedConnection = UserInputService.InputEnded:Connect(function(input)
			local dragging = dragInput.value
			if dragging and (input == dragging or input.UserInputType == dragging.UserInputType) then
				dragInput.value = nil
			end
		end)

		return function()
			changedConnection:Disconnect()
			endedConnection:Disconnect()
		end
	end, {})

	local fillColor = props.Dimmed and Config.FillDimmedColor or Config.FillColor
	local alpha = value / 100

	return Roact.createElement("Frame", {
		Name = "VolumeSlider_" .. (props.Label or ""),
		Size = props.Size,
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder,
		ZIndex = baseZIndex,
	}, {
		UIListLayout = Roact.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = Config.RowPadding,
		}),

		Label = Roact.createElement(FancyText, {
			Text = props.Label or "",
			Size = Config.LabelSize,
			TextColor3 = Config.LabelColor,
			StrokeColor = Config.LabelStrokeColor,
			StrokeThickness = Config.LabelStrokeThickness,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 1,
			ZIndex = baseZIndex + 1,
		}),

		-- Whole area is the hit box, the visible track sits in its middle
		TrackArea = Roact.createElement("TextButton", {
			Size = hasToggle and Config.TrackAreaSizeWithToggle or Config.TrackAreaSize,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = 2,
			ZIndex = baseZIndex + 1,
			[Roact.Event.InputBegan] = function(_, input)
				if not isPointerInput(input) then return end
				dragInput.value = input
				updateFromX(input.Position.X)
			end,
		}, {
			Track = Roact.createElement("Frame", {
				Size = UDim2.fromScale(Config.TrackWidth, Config.TrackHeight),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = baseZIndex + 1,
				[Roact.Ref] = trackRef.value,
			}, {
				Background = Roact.createElement(StudBackground, {
					ZIndex = baseZIndex + 1,
					BackgroundColor = Config.TrackColor,
					ImageTransparency = Config.TrackStudImageTransparency,
					CornerRadius = Config.TrackCornerRadius,
					StrokeColor = Config.TrackStrokeColor,
					StrokeThickness = Config.TrackStrokeThickness,
				}),

				Fill = Roact.createElement("Frame", {
					Size = UDim2.fromScale(alpha, 1),
					BackgroundColor3 = fillColor,
					BorderSizePixel = 0,
					ZIndex = baseZIndex + 2,
				}, {
					UICorner = Roact.createElement("UICorner", {
						CornerRadius = Config.TrackCornerRadius,
					}),
				}),

				Knob = Roact.createElement("Frame", {
					Size = UDim2.fromScale(Config.KnobSize, Config.KnobSize),
					Position = UDim2.fromScale(alpha, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					BackgroundColor3 = Config.KnobColor,
					BorderSizePixel = 0,
					ZIndex = baseZIndex + 4,
				}, {
					UICorner = Roact.createElement("UICorner", {
						CornerRadius = UDim.new(1, 0),
					}),
					UIStroke = Roact.createElement("UIStroke", {
						Color = Config.KnobStrokeColor,
						Thickness = Config.KnobStrokeThickness,
					}),
				}),
			}),
		}),

		Value = Roact.createElement(FancyText, {
			Text = string.format(Config.ValueFormat, math.round(value)),
			Size = Config.ValueSize,
			TextColor3 = Config.ValueColor,
			LayoutOrder = 3,
			ZIndex = baseZIndex + 1,
		}),

		Toggle = hasToggle and Roact.createElement(ObjectiveButton, {
			Text = props.ToggleOn and Config.ToggleOnText or Config.ToggleOffText,
			Variant = props.ToggleOn and "Claim" or "Unpin",
			Size = Config.ToggleSize,
			LayoutOrder = 4,
			OnClick = props.OnToggle,
			ZIndex = baseZIndex + 1,
		}) or nil,
	})
end

VolumeSlider = RoactHooks.new(Roact)(VolumeSlider)
return VolumeSlider
