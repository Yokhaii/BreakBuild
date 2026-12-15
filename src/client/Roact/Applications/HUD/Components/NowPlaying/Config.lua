return {
	-- Bottom left corner
	Position = UDim2.fromScale(0.006, 0.988),
	AnchorPoint = Vector2.new(0, 1),
	Size = UDim2.fromScale(0.2, 0.026),

	TextFormat = "♪  %s  ·  %s", -- title, composer
	TextColor = Color3.fromRGB(255, 255, 255),
	TextTransparency = 0.1,
	StrokeColor = Color3.fromRGB(0, 0, 0),
	StrokeThickness = 1.5,
	StrokeTransparency = 0.3,
	FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold),
	TextHeightRatio = 0.8, -- text size = frame height * ratio

	-- Scrolling when the text is wider than the frame
	ScrollSpeed = 30, -- pixels per second
	ScrollGap = 60, -- pixels between the end of the text and its repeat
	ScrollPause = 2, -- seconds at the start of each loop

	ZIndex = 5,
}
