return {
	-- Left panel (PanelFrame)
	PanelSize = UDim2.fromScale(0.6, 1.6),
	PanelPosition = UDim2.fromScale(-0.03, 1),
	PanelAnchorPoint = Vector2.new(1, 1),
	PanelAspectRatio = 0.65,

	-- Recipe panel content: filter buttons on top, recipe list under them (same as the Workbench)
	RecipeFilterSize = UDim2.fromScale(0.96, 0.06),
	RecipeFilterPosition = UDim2.fromScale(0.02, 0.015),
	RecipeListSize = UDim2.fromScale(1, 0.92),
	RecipeListPosition = UDim2.fromScale(0, 0.08),

	-- Top panel (TopPanelFrame) - sits above the backpack
	TopPanelSize = UDim2.fromScale(1, 0.4),
	TopPanelPosition = UDim2.fromScale(0.5, -0.03),
	TopPanelAnchorPoint = Vector2.new(0.5, 1),

	-- Title
	TitleText = "Furnace",
	TierTitleFormat = "%s · Tier %d",
	TitlePosition = UDim2.fromScale(0.02, 0),
	TitleSize = UDim2.fromScale(0.3, 0.2),
	TitleAnchorPoint = Vector2.new(0, 0),
	TitleZIndex = 14,

	-- Crafting area (input slots + arrow + output slot + craft button)
	CraftingAreaSize = UDim2.fromScale(0.96, 0.76),
	CraftingAreaPosition = UDim2.fromScale(0.5, 0.5),
	CraftingAreaAnchorPoint = Vector2.new(0.5, 0.5),
	CraftingAreaPadding = UDim.new(0.02, 0),

	-- Input area (ingredient row on top, fuel slot underneath)
	InputAreaSize = UDim2.fromScale(0.3, 1),
	InputAreaPadding = UDim.new(0.03, 0),
	InputRowSize = UDim2.fromScale(1, 0.48),
	IngredientSlotsByTier = { 1, 2, 3, 3 },
	FuelPlaceholderText = "\240\159\148\165",
	PlaceholderSize = UDim2.fromScale(0.5, 0.5),
	PlaceholderTransparency = 0.6,

	-- Item slots
	InputSlotSize = UDim2.fromScale(1, 1),
	OutputSlotSize = UDim2.fromScale(0.12, 0.48),
	MissingSlotBackgroundColor = Color3.fromRGB(110, 70, 70),
	MissingImageTransparency = 0.5,

	-- Arrow
	ArrowSize = UDim2.fromScale(0.08, 0.6),
	ArrowText = "\226\134\146",
	ArrowColor = Color3.fromRGB(200, 200, 200),
	ArrowFont = Font.fromEnum(Enum.Font.GothamBold),

	-- Max crafts per batch (CraftingService clamps to the same)
	MaxCraftCount = 99,

	-- Craft button
	CraftButtonPosition = UDim2.fromScale(0.92, 0.6),
	CraftButtonAnchorPoint = Vector2.new(0.5, 0.5),
	CraftButtonSize = UDim2.fromScale(0.14, 0.5),
	CraftButtonColor = Color3.fromRGB(210, 100, 30),
	CraftButtonStudImageTransparency = 0.7,
	CraftButtonText = "Smelt",
	CraftButtonTextColor = Color3.fromRGB(255, 255, 255),
	CraftButtonFont = Font.fromEnum(Enum.Font.GothamBold),
	CraftButtonCornerRadius = UDim.new(0.2, 0),
	CraftButtonPaddingH = UDim.new(0.05, 0),
	CraftButtonPaddingV = UDim.new(0.1, 0),

	-- Dropping a non-fuel item on the fuel slot is refused
	NotFuelMessage = "This item is not a fuel",
	ErrorColor = Color3.fromRGB(255, 80, 80),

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
	-- Matched smelt without enough fuel in the fuel slot: units in the slot / units needed
	MissingFuelStatus = "🔥 %d/%d fuel",
	-- Matched smelt's charge (Tier 3+)
	ChargeStatusFormat = "⚡ %d%% / %d%%", -- station charge / charge the smelt needs
	BoostStatusFormat = "⚡ Boost %d/%d", -- items the charge boosts / items in the smelt
	StatusPartialColor = Color3.fromRGB(255, 190, 60),

	-- Electricity (Tier 3+): Components/Crafting/ElectricityPanel, set apart left of the input area
	-- (same size as on the Workbench: the crafting area is a bit taller here)
	ElectricityAreaSize = UDim2.fromScale(0.24, 0.74),
	ElectricityGapSize = UDim2.fromScale(0.02, 0.74),
	NotElectricityMessage = "Only Electricity goes in this slot",

	-- Progress bar (on top panel)
	ProgressBarSize = UDim2.fromScale(0.9, 0.06),
	ProgressBarPosition = UDim2.fromScale(0.5, 0.97),
	ProgressBarAnchorPoint = Vector2.new(0.5, 1),
	ProgressBarBackgroundColor = Color3.fromRGB(40, 40, 40),
	ProgressBarFillColor = Color3.fromRGB(210, 100, 30),
	ProgressBarCornerRadius = UDim.new(0.5, 0),
}
