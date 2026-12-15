--[=[
	Settings Application
	Settings frame, opened from the Settings icon in the Roblox top bar (SettingsController).
	A scrolling list of sections; the Sound section (music player + volumes) is always first.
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
local Components = StarterPlayer.StarterPlayerScripts.Client.Roact.Components

-- Components
local PanelFrame = require(Components.Frames.PanelFrame)
local CloseButton = require(Components.Global.CloseButton)
local DarkOverlay = require(Components.Global.DarkOverlay)

local SoundSettings = require(script.Components.SoundSettings)

local Config = require(script.Config)

local function SettingsApplication(_, hooks)
	local currentFrame = RoduxHooks.useSelector(hooks, function(state)
		return state.UIReducer.CurrentFrame
	end)

	local onClose = hooks.useCallback(function()
		Knit.GetController("SettingsController"):CloseSettings()
	end, {})

	if currentFrame ~= Config.FrameName then
		return Roact.createElement("Frame", { Visible = false, Size = UDim2.fromScale(0, 0), BackgroundTransparency = 1 })
	end

	return Roact.createElement(DarkOverlay, {
		Name = "SettingsOverlay",
		ZIndex = Config.OverlayZIndex,
		OnClose = onClose,
	}, {
		Container = Roact.createElement("Frame", {
			Name = "SettingsContainer",
			Size = Config.ContainerSize,
			Position = Config.ContainerPosition,
			AnchorPoint = Config.ContainerAnchorPoint,
			BackgroundTransparency = 1,
			ZIndex = Config.PanelZIndex,
		}, {
			UIAspectRatioConstraint = Roact.createElement("UIAspectRatioConstraint", {
				AspectRatio = Config.ContainerAspectRatio,
			}),

			Panel = Roact.createElement(PanelFrame, {
				Name = "SettingsPanel",
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Title = Config.Title,
				ZIndex = Config.PanelZIndex,
			}, {
				List = Roact.createElement("ScrollingFrame", {
					Name = "SettingsList",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Active = true,
					ScrollBarThickness = Config.ScrollBarThickness,
					ScrollBarImageColor3 = Config.ScrollBarColor,
					CanvasSize = UDim2.fromScale(0, 0),
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					ScrollingDirection = Enum.ScrollingDirection.Y,
					ZIndex = Config.ContentZIndex,
				}, {
					UIPadding = Roact.createElement("UIPadding", {
						PaddingTop = Config.ListPadding,
						PaddingBottom = Config.ListPadding,
						PaddingLeft = Config.ListPadding,
						PaddingRight = Config.ListPadding,
					}),

					UIListLayout = Roact.createElement("UIListLayout", {
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = Config.SectionPadding,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Top,
					}),

					Sound = Roact.createElement(SoundSettings, {
						LayoutOrder = 1,
						ZIndex = Config.ContentZIndex,
					}),
				}),
			}),

			CloseButton = Roact.createElement(CloseButton, {
				Position = Config.CloseButtonPosition,
				AnchorPoint = Config.CloseButtonAnchorPoint,
				Size = Config.CloseButtonSize,
				OnClick = onClose,
				ZIndex = Config.ContentZIndex + 6,
			}),
		}),
	})
end

SettingsApplication = RoactHooks.new(Roact)(SettingsApplication)
return SettingsApplication
