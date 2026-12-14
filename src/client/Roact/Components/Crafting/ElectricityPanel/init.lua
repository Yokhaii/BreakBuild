--[=[
	ElectricityPanel
	A Tier 3+ station's electricity group (Workbench, Furnace), set apart on the left of the input
	slots: the charge % (small text), a phone-style battery filling with the charge (green > 50%,
	yellow, red <= 20%), the blue Electricity slot (drop target, small ⚡ icon in its corner) and the
	boost flick switch (knob up + yellow = ON).
	The station registers the drop zone on SlotRef (Electricity charges it, CraftingController:AddCharge).
	Props: Charge (0..100), BoostOn, OnToggleBoost(), SlotRef, Size, LayoutOrder, OnHoverStart, OnHoverEnd
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Roact = require(ReplicatedStorage.Packages.Roact)
local RoactHooks = require(ReplicatedStorage.Packages.Hooks)

local Components = StarterPlayer.StarterPlayerScripts.Client.Roact.Components
local ItemSlot = require(Components.Global.ItemSlot)

local Images = require(ReplicatedStorage.Shared.Data.Images)
local ItemData = require(ReplicatedStorage.Shared.Data.Items)
local ElectricityConfig = require(ReplicatedStorage.Shared.Config.ElectricityConfig)

local Config = require(script.Config)

local function ElectricityPanel(props, hooks)
	local charge = props.Charge or 0
	local boostOn = props.BoostOn == true

	local electricityConfig = ItemData.GetItem(ElectricityConfig.ItemName)
	local chargeRatio = math.clamp(charge / ElectricityConfig.MaxCharge, 0, 1)
	local batteryColor = Config.BatteryLowColor
	if chargeRatio > Config.BatteryHighThreshold then
		batteryColor = Config.BatteryHighColor
	elseif chargeRatio > Config.BatteryLowThreshold then
		batteryColor = Config.BatteryMidColor
	end

	return Roact.createElement("Frame", {
		Name = "ElectricityArea",
		Size = props.Size,
		BackgroundTransparency = 1,
		ZIndex = 12,
		LayoutOrder = props.LayoutOrder,
	}, {
		UIListLayout = Roact.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = Config.Padding,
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
				Color = Config.ChargeTextStrokeColor,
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
				OnHoverStart = props.OnHoverStart,
				OnHoverEnd = props.OnHoverEnd,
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
				[Roact.Ref] = props.SlotRef,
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
			[Roact.Event.MouseButton1Click] = props.OnToggleBoost,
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
end

ElectricityPanel = RoactHooks.new(Roact)(ElectricityPanel)
return ElectricityPanel
