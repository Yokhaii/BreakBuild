return {
	FrameName = "Settings",
	Title = "Settings",

	-- Centered panel
	ContainerSize = UDim2.fromScale(0.42, 0.82),
	ContainerPosition = UDim2.fromScale(0.5, 0.5),
	ContainerAnchorPoint = Vector2.new(0.5, 0.5),
	ContainerAspectRatio = 0.85,

	-- Close button (top-right corner of the panel)
	CloseButtonPosition = UDim2.fromScale(0.985, 0.012),
	CloseButtonAnchorPoint = Vector2.new(1, 0),
	CloseButtonSize = UDim2.fromScale(0.08, 0.08),

	-- Scrolling list of settings sections (sound first, always at the top)
	ListPadding = UDim.new(0.02, 0),
	SectionPadding = UDim.new(0.02, 0),
	ScrollBarThickness = 6,
	ScrollBarColor = Color3.fromRGB(100, 100, 120),

	-- Layering
	OverlayZIndex = 10,
	PanelZIndex = 12,
	ContentZIndex = 14,
}
