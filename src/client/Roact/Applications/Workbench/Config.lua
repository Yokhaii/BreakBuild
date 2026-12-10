return {
	-- Left panel (PanelFrame) - same pattern as DevItemPicker
	PanelSize = UDim2.fromScale(0.6, 1.6),
	PanelPosition = UDim2.fromScale(-0.03, 1),
	PanelAnchorPoint = Vector2.new(1, 1),
	PanelAspectRatio = 0.65,

	-- Recipe panel content: filter buttons on top, recipe list under them
	RecipeFilterSize = UDim2.fromScale(0.96, 0.06),
	RecipeFilterPosition = UDim2.fromScale(0.02, 0.015),
	RecipeListSize = UDim2.fromScale(1, 0.92),
	RecipeListPosition = UDim2.fromScale(0, 0.08),

	-- Top panel (TopPanelFrame) - sits above the backpack
	TopPanelSize = UDim2.fromScale(1, 0.4),
	TopPanelPosition = UDim2.fromScale(0.5, -0.03),
	TopPanelAnchorPoint = Vector2.new(0.5, 1),

	-- Title
	TitleText = "Workbench",
	TitlePosition = UDim2.fromScale(0.02, 0),
	TitleSize = UDim2.fromScale(0.3, 0.2),
	TitleAnchorPoint = Vector2.new(0, 0),
	TitleZIndex = 14,

	-- Crafting area (input slots + arrow + output slot + craft button)
	CraftingAreaSize = UDim2.fromScale(0.96, 0.7),
	CraftingAreaPosition = UDim2.fromScale(0.5, 0.6),
	CraftingAreaAnchorPoint = Vector2.new(0.5, 0.5),
	CraftingAreaPadding = UDim.new(0.02, 0),

	-- Item slots
	SlotSize = UDim2.fromScale(0.12, 0.8),
	IngredientSlotsByTier = { 2, 3, 3, 3 }, -- input slots shown per station tier
	MaxInputSlots = 4, -- extra pool items get their own slot, up to this
	MaxCraftCount = 99, -- most sets one craft can take (the server clamps to 99 too)
	TierTitleFormat = "%s · Tier %d",
	MissingSlotBackgroundColor = Color3.fromRGB(110, 70, 70),
	MissingImageTransparency = 0.5,

	-- Arrow
	ArrowSize = UDim2.fromScale(0.08, 0.6),
	ArrowText = "→",
	ArrowColor = Color3.fromRGB(200, 200, 200),
	ArrowFont = Font.fromEnum(Enum.Font.GothamBold),

	-- Craft button
	CraftButtonPosition = UDim2.fromScale(0.92, 0.6),
	CraftButtonAnchorPoint = Vector2.new(0.5, 0.5),
	CraftButtonSize = UDim2.fromScale(0.14, 0.5),
	CraftButtonColor = Color3.fromRGB(80, 180, 80),
	CraftButtonStudImageTransparency = 0.7,
	CraftButtonText = "Craft",
	CraftButtonTextColor = Color3.fromRGB(255, 255, 255),
	CraftButtonFont = Font.fromEnum(Enum.Font.GothamBold),
	CraftButtonCornerRadius = UDim.new(0.2, 0),
	CraftButtonPaddingH = UDim.new(0.05, 0),
	CraftButtonPaddingV = UDim.new(0.1, 0),

	-- Cancel button (replaces the craft button while crafting)
	CancelButtonText = "Cancel",
	CancelButtonColor = Color3.fromRGB(180, 50, 50),

	-- Craft status ("3/10 · 4:12"), top right
	StatusPosition = UDim2.fromScale(0.97, 0.04),
	StatusSize = UDim2.fromScale(0.4, 0.13),
	StatusAnchorPoint = Vector2.new(1, 0),
	StatusTextColor = Color3.fromRGB(255, 255, 255),
	StatusStrokeColor = Color3.fromRGB(0, 0, 0),
	StatusStrokeThickness = 1.5,
	StatusFont = Font.fromEnum(Enum.Font.GothamBold),

	-- Status colors before crafting (charge of the matched craft)
	ChargeStatusFormat = "⚡ %d%% / %d%%", -- station charge / charge the craft needs
	BoostStatusFormat = "⚡ Boost %d/%d", -- items the charge boosts / items in the craft
	StatusMissingColor = Color3.fromRGB(255, 80, 80),
	StatusPartialColor = Color3.fromRGB(255, 190, 60),
	ErrorColor = Color3.fromRGB(255, 80, 80),

	-- Electricity (Tier 3+): charge %, battery, Electricity slot, boost switch, set apart left of the
	-- input slots
	ElectricityAreaSize = UDim2.fromScale(0.24, 0.8),
	ElectricSlotSize = UDim2.fromScale(0.1, 0.8), -- input/output slots on a Tier 3+ Workbench (narrower: the row is wider)
	ElectricityAreaPadding = UDim.new(0.03, 0),
	ElectricityGapSize = UDim2.fromScale(0.02, 0.8),
	NotElectricityMessage = "Only Electricity goes in this slot",

	ChargeTextSize = UDim2.fromScale(0.17, 0.32),
	ChargeTextFormat = "%d%%",
	ChargeTextColor = Color3.fromRGB(255, 255, 255),
	ChargeTextFont = Font.fromEnum(Enum.Font.GothamBold),
	ChargeTextStrokeThickness = 1,

	BatterySize = UDim2.fromScale(0.15, 0.8),
	BatteryAspectRatio = 0.45,
	BatteryBodySize = UDim2.fromScale(1, 0.9),
	BatteryNubSize = UDim2.fromScale(0.4, 0.08),
	BatteryCornerRadius = UDim.new(0.15, 0),
	BatteryNubCornerRadius = UDim.new(0.3, 0),
	BatteryFillCornerRadius = UDim.new(0.1, 0),
	BatteryPadding = UDim.new(0.1, 0),
	BatteryStrokeThickness = 2,
	BatteryBodyColor = Color3.fromRGB(25, 25, 30),
	BatteryTrackColor = Color3.fromRGB(55, 55, 60),
	BatteryHighColor = Color3.fromRGB(90, 210, 90), -- above BatteryHighThreshold
	BatteryMidColor = Color3.fromRGB(255, 200, 40),
	BatteryLowColor = Color3.fromRGB(230, 70, 60), -- at or under BatteryLowThreshold
	BatteryHighThreshold = 0.5,
	BatteryLowThreshold = 0.2,

	ChargeSlotSize = UDim2.fromScale(0.42, 1),
	ChargeSlotColor = Color3.fromRGB(70, 80, 120),
	ChargeSlotIconSize = UDim2.fromScale(0.3, 0.3),
	ChargeSlotIconPosition = UDim2.fromScale(0.06, 0.06),
	ChargeSlotIconTransparency = 0.2,

	SwitchSize = UDim2.fromScale(0.15, 1),
	SwitchAspectRatio = 0.45,
	SwitchCornerRadius = UDim.new(0.25, 0),
	SwitchTrackColor = Color3.fromRGB(35, 35, 40),
	SwitchStrokeColor = Color3.fromRGB(0, 0, 0),
	SwitchStrokeThickness = 2,
	SwitchKnobSize = UDim2.fromScale(0.8, 0.45),
	SwitchKnobOnPosition = UDim2.fromScale(0.5, 0.05),
	SwitchKnobOffPosition = UDim2.fromScale(0.5, 0.95),
	SwitchOnColor = Color3.fromRGB(255, 200, 40),
	SwitchOffColor = Color3.fromRGB(110, 110, 115),
	SwitchLabelSize = UDim2.fromScale(0.9, 0.2),
	SwitchLabelOnPosition = UDim2.fromScale(0.5, 0.75),
	SwitchLabelOffPosition = UDim2.fromScale(0.5, 0.25),
	SwitchLabelColor = Color3.fromRGB(255, 255, 255),
	SwitchLabelFont = Font.fromEnum(Enum.Font.GothamBold),
	SwitchOnText = "ON",
	SwitchOffText = "OFF",

	-- Progress bar (on top panel)
	ProgressBarSize = UDim2.fromScale(0.9, 0.06),
	ProgressBarPosition = UDim2.fromScale(0.5, 0.95),
	ProgressBarAnchorPoint = Vector2.new(0.5, 1),
	ProgressBarBackgroundColor = Color3.fromRGB(40, 40, 40),
	ProgressBarFillColor = Color3.fromRGB(80, 200, 80),
	ProgressBarCornerRadius = UDim.new(0.5, 0),
}
