return {
	-- Whole section: full width, height = width / SectionAspectRatio
	SectionAspectRatio = 0.76,

	-- Cards (same look as the objective cards)
	CardStudBackgroundColor = Color3.fromRGB(145, 145, 145),
	CardStudImageTransparency = 0.7,
	CardStrokeColor = Color3.fromRGB(255, 255, 255),
	CardStrokeThickness = 2,
	CardStrokeTransparency = 0.87,
	CardCornerRadius = UDim.new(0.03, 0),
	CardPaddingHorizontal = UDim.new(0.04, 0),
	CardPaddingVertical = UDim.new(0.025, 0),
	CardListPadding = UDim.new(0.008, 0),

	MusicCardSize = UDim2.fromScale(1, 0.705),
	MusicCardPosition = UDim2.fromScale(0, 0),
	VolumeCardSize = UDim2.fromScale(1, 0.27),
	VolumeCardPosition = UDim2.fromScale(0, 1),
	VolumeCardAnchorPoint = Vector2.new(0, 1),

	-- Section labels ("MUSIC", "VOLUME")
	HeaderSize = UDim2.fromScale(1, 0.043),
	HeaderColor = Color3.fromRGB(60, 60, 60),
	MusicHeaderText = "MUSIC",
	VolumeHeaderText = "VOLUME",
	VolumeHeaderSize = UDim2.fromScale(1, 0.13),

	-- Now playing
	ComposerSize = UDim2.fromScale(1, 0.054),
	ComposerColor = Color3.fromRGB(60, 60, 60),

	TitleSize = UDim2.fromScale(1, 0.081),
	TitleColor = Color3.fromRGB(20, 20, 20),

	RecorderSize = UDim2.fromScale(1, 0.038),
	RecorderFormat = "Recorded, produced and published by: %s",
	TextColor = Color3.fromRGB(70, 70, 70),
	TextFont = Font.fromEnum(Enum.Font.Gotham),

	NoTrackComposer = "-",
	NoTrackTitle = "Loading music...",

	-- Composer image (portrait, cropped to fit)
	ImageAreaSize = UDim2.fromScale(1, 0.52),
	ImageAspectRatio = 0.75,
	ImageCornerRadius = UDim.new(0.03, 0),
	ImageStrokeColor = Color3.fromRGB(0, 0, 0),
	ImageStrokeThickness = 2,
	ImageBackgroundColor = Color3.fromRGB(60, 60, 60),

	-- Previous / Next (small square buttons under the image)
	ControlsSize = UDim2.fromScale(1, 0.065),
	ControlsPadding = UDim.new(0.04, 0),
	ControlButtonSize = UDim2.fromScale(1, 1),
	ControlButtonAspectRatio = 1.3,
	PreviousText = "◀",
	NextText = "▶",

	-- Credits (under everything in the music card)
	CopyrightSize = UDim2.fromScale(1, 0.034),
	WebsiteSize = UDim2.fromScale(1, 0.041),
	WebsiteColor = Color3.fromRGB(20, 20, 20),
	WebsiteFont = Font.fromEnum(Enum.Font.GothamBold),

	-- Volume rows
	VolumeRowSize = UDim2.fromScale(1, 0.24),
	MusicLabel = "Music",
	UILabel = "UI",
	MiscLabel = "Misc",
}
