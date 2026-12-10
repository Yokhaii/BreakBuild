return {
	-- Frame sizing & position (to the right of the parent panel)
	FrameSize = UDim2.fromScale(0.6, 1.6),
	FramePosition = UDim2.fromScale(1.03, 1),
	FrameAnchorPoint = Vector2.new(0, 1),
	AspectRatio = 0.65,

	-- Clear inventory button (top), item grid under it
	ClearButtonPosition = UDim2.fromScale(0.5, 0.015),
	ClearButtonSize = UDim2.fromScale(0.95, 0.06),
	ClearText = "Clear inventory",
	ClearConfirmText = "Click again to confirm",
	ClearColor = Color3.fromRGB(200, 70, 70),
	ClearConfirmColor = Color3.fromRGB(230, 140, 40),
	ClearConfirmTime = 3,
	GridPosition = UDim2.fromScale(0.5, 0.985),
	GridSize = UDim2.fromScale(0.95, 0.895),

	-- Grid layout
	GridColumns = 4,
	CellPadding = UDim2.new(0.02, 0, 0.01, 0),

	-- Slot styling
	SlotCornerRadius = UDim.new(0.15, 0),
	SlotBackgroundColor = Color3.fromRGB(85, 85, 85),
	SlotStudImageTransparency = 0.91,
	SlotStrokeColor = Color3.fromRGB(0, 0, 0),
	SlotStrokeThickness = 2,
	SlotStrokeTransparency = 1,

	-- Dev whitelist
	DevUserIds = {
		4882453838, -- Yokhaii
	},
}
