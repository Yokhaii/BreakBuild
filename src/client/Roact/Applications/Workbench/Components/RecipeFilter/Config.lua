return {
	Size = UDim2.fromScale(1, 0.07),
	MaxButtons = 4, -- button width = 1 / MaxButtons of the row (Default + 3 tiers fit)

	ButtonCornerRadius = UDim.new(0.2, 0),
	ButtonFont = Font.fromEnum(Enum.Font.GothamMedium),
	ButtonTextColor = Color3.fromRGB(220, 220, 220),
	ButtonStudImageTransparency = 0.7,
	ButtonPaddingH = UDim.new(0.06, 0),
	ButtonPaddingV = UDim.new(0.15, 0),
	ButtonSpacing = UDim.new(0.02, 0),

	-- Checked filter: darker, white text, light outline
	ActiveColor = Color3.fromRGB(60, 60, 60),
	ActiveTextColor = Color3.fromRGB(255, 255, 255),
	ActiveStrokeColor = Color3.fromRGB(255, 255, 255),
	ActiveStrokeThickness = 1.5,
	InactiveColor = Color3.fromRGB(110, 110, 110),

	DefaultLabel = "Default",
	TierLabelFormat = "Tier %d",
}
