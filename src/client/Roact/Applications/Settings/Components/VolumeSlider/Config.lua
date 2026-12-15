return {
	-- Row: label | slider | value | (toggle button)
	LabelSize = UDim2.fromScale(0.2, 0.7),
	LabelColor = Color3.fromRGB(40, 40, 40),
	LabelStrokeColor = Color3.fromRGB(160, 160, 160),
	LabelStrokeThickness = 1.5,

	TrackAreaSize = UDim2.fromScale(0.5, 1),
	TrackAreaSizeWithToggle = UDim2.fromScale(0.44, 1),
	TrackWidth = 0.9, -- of the hit area, leaves room for the knob at both ends
	TrackHeight = 0.32,
	TrackColor = Color3.fromRGB(60, 60, 60),
	TrackStudImageTransparency = 0.7,
	TrackCornerRadius = UDim.new(1, 0),
	TrackStrokeColor = Color3.fromRGB(0, 0, 0),
	TrackStrokeThickness = 2,

	FillColor = Color3.fromRGB(70, 150, 70),
	FillDimmedColor = Color3.fromRGB(120, 120, 120),

	KnobSize = 1.9, -- relative to the track height
	KnobColor = Color3.fromRGB(255, 255, 255),
	KnobStrokeColor = Color3.fromRGB(0, 0, 0),
	KnobStrokeThickness = 2,

	ValueSize = UDim2.fromScale(0.13, 0.6),
	ValueFormat = "%d%%",
	ValueColor = Color3.fromRGB(255, 255, 255),

	ToggleSize = UDim2.fromScale(0.15, 0.7),
	ToggleOnText = "ON",
	ToggleOffText = "OFF",

	RowPadding = UDim.new(0.025, 0),
}
