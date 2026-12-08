--[=[
	RecipeFilter
	Toggle buttons above a station's recipe list (Workbench: "Default", "Tier 1", "Tier 2"...;
	Furnace: "Tier 1", "Tier 2"...).
	Only one can be selected at a time; with none selected the list shows every recipe.
	Props: Filters = { key } ("Default" or a tier number), Active = selected key or nil, OnToggle(key),
	Size, Position, ZIndex
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Roact = require(ReplicatedStorage.Packages.Roact)
local RoactHooks = require(ReplicatedStorage.Packages.Hooks)

local Components = StarterPlayer.StarterPlayerScripts.Client.Roact.Components
local StudBackground = require(Components.Global.StudBackground)

local Config = require(script.Config)

local function RecipeFilter(props, hooks)
	local filters = props.Filters or {}
	local active = props.Active
	local baseZIndex = props.ZIndex or 12

	local buttons = {}
	for i, key in ipairs(filters) do
		local isActive = active == key
		local label = key == "Default" and Config.DefaultLabel or string.format(Config.TierLabelFormat, key)

		buttons["Filter_" .. tostring(key)] = Roact.createElement("TextButton", {
			Size = UDim2.fromScale(1 / Config.MaxButtons - 0.02, 1),
			BackgroundTransparency = 1,
			Text = label,
			TextColor3 = isActive and Config.ActiveTextColor or Config.ButtonTextColor,
			TextScaled = true,
			FontFace = Config.ButtonFont,
			AutoButtonColor = false,
			LayoutOrder = i,
			ZIndex = baseZIndex + 2,
			[Roact.Event.MouseButton1Click] = function()
				props.OnToggle(key)
			end,
		}, {
			UICorner = Roact.createElement("UICorner", {
				CornerRadius = Config.ButtonCornerRadius,
			}),
			StudBackground = Roact.createElement(StudBackground, {
				ZIndex = baseZIndex + 1,
				BackgroundColor = isActive and Config.ActiveColor or Config.InactiveColor,
				ImageTransparency = Config.ButtonStudImageTransparency,
				CornerRadius = Config.ButtonCornerRadius,
			}),
			UIStroke = isActive and Roact.createElement("UIStroke", {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Config.ActiveStrokeColor,
				Thickness = Config.ActiveStrokeThickness,
			}) or nil,
			UIPadding = Roact.createElement("UIPadding", {
				PaddingLeft = Config.ButtonPaddingH,
				PaddingRight = Config.ButtonPaddingH,
				PaddingTop = Config.ButtonPaddingV,
				PaddingBottom = Config.ButtonPaddingV,
			}),
		})
	end

	return Roact.createElement("Frame", {
		Size = props.Size or Config.Size,
		Position = props.Position or UDim2.fromScale(0, 0),
		BackgroundTransparency = 1,
		ZIndex = baseZIndex,
	}, {
		UIListLayout = Roact.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = Config.ButtonSpacing,
		}),
		Buttons = Roact.createFragment(buttons),
	})
end

RecipeFilter = RoactHooks.new(Roact)(RecipeFilter)
return RecipeFilter
