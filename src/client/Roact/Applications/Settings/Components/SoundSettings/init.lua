--[=[
	SoundSettings Component
	Sound section of the Settings frame (always the first section):
	  - music card: composer, song title, recorder, composer image, small Previous / Next, then the
	    Classicals.de credit and website (selectable text, links can't be opened in game)
	  - volume card: Music (with ON/OFF), UI and Misc volume sliders
	Reads SoundReducer, calls SoundController.

	Props:
		LayoutOrder, ZIndex
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Roact = require(ReplicatedStorage.Packages.Roact)
local RoactHooks = require(ReplicatedStorage.Packages.Hooks)
local RoduxHooks = require(ReplicatedStorage.Packages.Roduxhooks)
local Knit = require(ReplicatedStorage.Packages.Knit)

local Components = StarterPlayer.StarterPlayerScripts.Client.Roact.Components
local StudBackground = require(Components.Global.StudBackground)
local FancyText = require(Components.Global.FancyText)
local ObjectiveButton = require(Components.Objectives.ObjectiveButton)

local VolumeSlider = require(script.Parent.VolumeSlider)

local MusicData = require(ReplicatedStorage.Shared.Data.MusicData)

local Config = require(script.Config)

local function createCard(name: string, props, zIndex: number, children)
	children.UIPadding = Roact.createElement("UIPadding", {
		PaddingLeft = Config.CardPaddingHorizontal,
		PaddingRight = Config.CardPaddingHorizontal,
		PaddingTop = Config.CardPaddingVertical,
		PaddingBottom = Config.CardPaddingVertical,
	})
	children.UIListLayout = Roact.createElement("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = Config.CardListPadding,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	})

	return Roact.createElement("Frame", {
		Name = name,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		ZIndex = zIndex,
	}, {
		CardBackground = Roact.createElement(StudBackground, {
			ZIndex = zIndex,
			BackgroundColor = Config.CardStudBackgroundColor,
			ImageTransparency = Config.CardStudImageTransparency,
			CornerRadius = Config.CardCornerRadius,
			StrokeColor = Config.CardStrokeColor,
			StrokeThickness = Config.CardStrokeThickness,
			StrokeTransparency = Config.CardStrokeTransparency,
		}),

		Content = Roact.createElement("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = zIndex + 1,
		}, children),
	})
end

local function createText(props)
	return Roact.createElement("TextLabel", {
		Text = props.Text,
		Size = props.Size,
		BackgroundTransparency = 1,
		TextColor3 = props.TextColor3 or Config.TextColor,
		TextScaled = true,
		TextWrapped = true,
		FontFace = props.FontFace or Config.TextFont,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
	})
end

local function SoundSettings(props, hooks)
	local baseZIndex = props.ZIndex or 1

	local soundState = RoduxHooks.useSelector(hooks, function(state)
		return state.SoundReducer
	end)

	-- Height = width / SectionAspectRatio. Not a UIAspectRatioConstraint: inside the auto-sized
	-- ScrollingFrame it is capped by the visible height and shrinks the section's width
	local sectionRef = hooks.useValue(Roact.createRef())
	local sectionHeight, setSectionHeight = hooks.useBinding(0)

	hooks.useEffect(function()
		local section = sectionRef.value:getValue()
		if not section then return end

		local function updateHeight()
			setSectionHeight(section.AbsoluteSize.X / Config.SectionAspectRatio)
		end
		updateHeight()

		local connection = section:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateHeight)
		return function()
			connection:Disconnect()
		end
	end, {})

	local track = MusicData.GetTrack(soundState.CurrentTrackId)
	local imageId = MusicData.GetImage(track)

	local onPrevious = hooks.useCallback(function()
		Knit.GetController("SoundController"):PreviousTrack()
	end, {})
	local onNext = hooks.useCallback(function()
		Knit.GetController("SoundController"):NextTrack()
	end, {})
	local onToggleMusic = hooks.useCallback(function()
		Knit.GetController("SoundController"):ToggleMusic()
	end, {})

	local function onVolumeChange(category: string)
		return function(value: number)
			Knit.GetController("SoundController"):SetVolume(category, value)
		end
	end

	local zContent = baseZIndex + 2

	return Roact.createElement("Frame", {
		Name = "SoundSettings",
		Size = sectionHeight:map(function(height)
			return UDim2.new(1, 0, 0, height)
		end),
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder,
		ZIndex = baseZIndex,
		[Roact.Ref] = sectionRef.value,
	}, {
		MusicCard = createCard("MusicCard", {
			Size = Config.MusicCardSize,
			Position = Config.MusicCardPosition,
		}, baseZIndex, {
			Header = Roact.createElement(FancyText, {
				Text = Config.MusicHeaderText,
				Size = Config.HeaderSize,
				TextColor3 = Config.HeaderColor,
				TextXAlignment = Enum.TextXAlignment.Left,
				StrokeTransparency = 1,
				LayoutOrder = 1,
				ZIndex = zContent,
			}),

			Composer = Roact.createElement(FancyText, {
				Text = track and track.composer or Config.NoTrackComposer,
				Size = Config.ComposerSize,
				TextColor3 = Config.ComposerColor,
				TextXAlignment = Enum.TextXAlignment.Left,
				StrokeTransparency = 1,
				LayoutOrder = 2,
				ZIndex = zContent,
			}),

			Title = Roact.createElement(FancyText, {
				Text = track and track.title or Config.NoTrackTitle,
				Size = Config.TitleSize,
				TextColor3 = Config.TitleColor,
				TextXAlignment = Enum.TextXAlignment.Left,
				StrokeTransparency = 1,
				LayoutOrder = 3,
				ZIndex = zContent,
			}),

			Recorder = createText({
				Text = string.format(Config.RecorderFormat, MusicData.Recorder),
				Size = Config.RecorderSize,
				LayoutOrder = 4,
				ZIndex = zContent,
			}),

			ImageArea = Roact.createElement("Frame", {
				Size = Config.ImageAreaSize,
				BackgroundTransparency = 1,
				LayoutOrder = 5,
				ZIndex = zContent,
			}, {
				Image = Roact.createElement("ImageLabel", {
					Size = UDim2.fromScale(1, 1),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Config.ImageBackgroundColor,
					Image = imageId and ("rbxassetid://" .. imageId) or "",
					ScaleType = Enum.ScaleType.Crop,
					ZIndex = zContent,
				}, {
					UIAspectRatioConstraint = Roact.createElement("UIAspectRatioConstraint", {
						AspectRatio = Config.ImageAspectRatio,
					}),
					UICorner = Roact.createElement("UICorner", {
						CornerRadius = Config.ImageCornerRadius,
					}),
					UIStroke = Roact.createElement("UIStroke", {
						Color = Config.ImageStrokeColor,
						Thickness = Config.ImageStrokeThickness,
					}),
				}),
			}),

			Controls = Roact.createElement("Frame", {
				Size = Config.ControlsSize,
				BackgroundTransparency = 1,
				LayoutOrder = 6,
				ZIndex = zContent,
			}, {
				UIListLayout = Roact.createElement("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					SortOrder = Enum.SortOrder.LayoutOrder,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = Config.ControlsPadding,
				}),

				Previous = Roact.createElement(ObjectiveButton, {
					Text = Config.PreviousText,
					Variant = "Neutral",
					Size = Config.ControlButtonSize,
					AspectRatio = Config.ControlButtonAspectRatio,
					LayoutOrder = 1,
					OnClick = onPrevious,
					ZIndex = zContent,
				}),

				Next = Roact.createElement(ObjectiveButton, {
					Text = Config.NextText,
					Variant = "Neutral",
					Size = Config.ControlButtonSize,
					AspectRatio = Config.ControlButtonAspectRatio,
					LayoutOrder = 2,
					OnClick = onNext,
					ZIndex = zContent,
				}),
			}),

			Copyright = createText({
				Text = track and track.copyright or "",
				Size = Config.CopyrightSize,
				LayoutOrder = 7,
				ZIndex = zContent,
			}),

			-- Roblox can't open outside links: a read-only TextBox so the address can be selected and copied
			Website = Roact.createElement("TextBox", {
				Text = MusicData.Website,
				Size = Config.WebsiteSize,
				BackgroundTransparency = 1,
				TextColor3 = Config.WebsiteColor,
				TextScaled = true,
				FontFace = Config.WebsiteFont,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextEditable = false,
				ClearTextOnFocus = false,
				LayoutOrder = 8,
				ZIndex = zContent,
			}),
		}),

		VolumeCard = createCard("VolumeCard", {
			Size = Config.VolumeCardSize,
			Position = Config.VolumeCardPosition,
			AnchorPoint = Config.VolumeCardAnchorPoint,
		}, baseZIndex, {
			Header = Roact.createElement(FancyText, {
				Text = Config.VolumeHeaderText,
				Size = Config.VolumeHeaderSize,
				TextColor3 = Config.HeaderColor,
				TextXAlignment = Enum.TextXAlignment.Left,
				StrokeTransparency = 1,
				LayoutOrder = 1,
				ZIndex = zContent,
			}),

			Music = Roact.createElement(VolumeSlider, {
				Label = Config.MusicLabel,
				Value = soundState.Volumes.MUSIC,
				OnChange = onVolumeChange("MUSIC"),
				Dimmed = soundState.MusicMuted,
				ToggleOn = not soundState.MusicMuted,
				OnToggle = onToggleMusic,
				Size = Config.VolumeRowSize,
				LayoutOrder = 2,
				ZIndex = zContent,
			}),

			UI = Roact.createElement(VolumeSlider, {
				Label = Config.UILabel,
				Value = soundState.Volumes.UI,
				OnChange = onVolumeChange("UI"),
				Size = Config.VolumeRowSize,
				LayoutOrder = 3,
				ZIndex = zContent,
			}),

			Misc = Roact.createElement(VolumeSlider, {
				Label = Config.MiscLabel,
				Value = soundState.Volumes.MISC,
				OnChange = onVolumeChange("MISC"),
				Size = Config.VolumeRowSize,
				LayoutOrder = 4,
				ZIndex = zContent,
			}),
		}),
	})
end

SoundSettings = RoactHooks.new(Roact)(SoundSettings)
return SoundSettings
