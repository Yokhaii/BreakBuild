return {
	-- Roblox's touch jump button (PlayerModule TouchJump): 70px on small screens (shortest
	-- side <= 500px), 120px otherwise, anchored to the bottom right corner. The RotateButton
	-- sits just to its left, centred on it, so it never covers it.
	SmallScreenMaxAxis = 500,
	JumpSizeSmall = 70,
	JumpSizeLarge = 120,
	SizeRatio = 0.5, -- of the jump button
	Gap = 12, -- pixels between the RotateButton and the jump button

	-- Colors (same as the ViewButton)
	HoverColor = Color3.fromRGB(100, 150, 210),
	DefaultColor = Color3.fromRGB(70, 120, 180),
	TextColor = Color3.fromRGB(255, 255, 255),

	-- StudBackground
	StudImageTransparency = 0.4,
	CornerRadius = UDim.new(0.5, 0),

	-- Icon and text (an emoji: the game fonts have no arrow glyphs like ↻)
	Icon = "🔄",
	IconSize = UDim2.fromScale(0.7, 0.55),
	IconPosition = UDim2.fromScale(0.5, 0.4),
	Text = "ROTATE",
	TextSize = UDim2.fromScale(0.8, 0.22),
	TextPosition = UDim2.fromScale(0.5, 0.78),
	Font = Font.fromEnum(Enum.Font.GothamBold),
	TextStrokeThickness = 1,
	TextStrokeColor = Color3.fromRGB(0, 0, 0),

	-- Border Stroke
	StrokeThickness = 2,
	StrokeColor = Color3.fromRGB(0, 0, 0),
	StrokeTransparency = 0,

	ZIndex = 5,
}
