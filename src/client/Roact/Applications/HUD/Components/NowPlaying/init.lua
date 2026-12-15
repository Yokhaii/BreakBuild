--[=[
	NowPlaying Component
	Bottom left text with the music playing for this player ("♪ title · composer").
	Scrolls like a marquee (with a pause at the start of each loop) when it is wider than its frame.
	Reads SoundReducer.CurrentTrackId (set by SoundController).
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Roact = require(ReplicatedStorage.Packages.Roact)
local RoactHooks = require(ReplicatedStorage.Packages.Hooks)
local RoduxHooks = require(ReplicatedStorage.Packages.Roduxhooks)

local MusicData = require(ReplicatedStorage.Shared.Data.MusicData)

local Config = require(script.Config)

local function NowPlaying(_, hooks)
	local trackId = RoduxHooks.useSelector(hooks, function(state)
		return state.SoundReducer.CurrentTrackId
	end)

	local containerRef = hooks.useValue(Roact.createRef())
	local labelRef = hooks.useValue(Roact.createRef())
	local textSize, setTextSize = hooks.useState(14)
	local scrollOffset, setScrollOffset = hooks.useBinding(0)
	local loopWidth, setLoopWidth = hooks.useBinding(0) -- 0 = no scrolling (repeat hidden)

	local track = MusicData.GetTrack(trackId)
	local text = track and string.format(Config.TextFormat, track.title, track.composer) or ""

	-- Text size follows the frame height
	hooks.useEffect(function()
		local container = containerRef.value:getValue()
		if not container then return end

		local function updateTextSize()
			setTextSize(math.max(math.floor(container.AbsoluteSize.Y * Config.TextHeightRatio), 1))
		end
		updateTextSize()

		local connection = container:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateTextSize)
		return function()
			connection:Disconnect()
		end
	end, {})

	-- Marquee
	hooks.useEffect(function()
		local container = containerRef.value:getValue()
		local label = labelRef.value:getValue()
		if not container or not label then return end

		local offset = 0
		local pauseLeft = Config.ScrollPause
		setScrollOffset(0)

		local connection = RunService.Heartbeat:Connect(function(deltaTime)
			local textWidth = label.TextBounds.X
			if textWidth <= container.AbsoluteSize.X then
				offset = 0
				pauseLeft = Config.ScrollPause
				setLoopWidth(0)
				setScrollOffset(0)
				return
			end

			local width = textWidth + Config.ScrollGap
			setLoopWidth(width)

			if pauseLeft > 0 then
				pauseLeft -= deltaTime
				return
			end

			offset += Config.ScrollSpeed * deltaTime
			if offset >= width then
				offset = 0
				pauseLeft = Config.ScrollPause
			end
			setScrollOffset(offset)
		end)

		return function()
			connection:Disconnect()
		end
	end, { text, textSize })

	local function createLabel(name: string, ref, position)
		return Roact.createElement("TextLabel", {
			Name = name,
			Size = UDim2.fromScale(1, 1),
			Position = position,
			BackgroundTransparency = 1,
			Text = text,
			TextColor3 = Config.TextColor,
			TextTransparency = Config.TextTransparency,
			TextSize = textSize,
			TextScaled = false,
			TextWrapped = false,
			FontFace = Config.FontFace,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = Config.ZIndex,
			[Roact.Ref] = ref,
		}, {
			UIStroke = Roact.createElement("UIStroke", {
				Color = Config.StrokeColor,
				Thickness = Config.StrokeThickness,
				Transparency = Config.StrokeTransparency,
			}),
		})
	end

	return Roact.createElement("Frame", {
		Name = "NowPlaying",
		Position = Config.Position,
		AnchorPoint = Config.AnchorPoint,
		Size = Config.Size,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = track ~= nil,
		ZIndex = Config.ZIndex,
		[Roact.Ref] = containerRef.value,
	}, {
		Strip = Roact.createElement("Frame", {
			Size = UDim2.fromScale(1, 1),
			Position = scrollOffset:map(function(value)
				return UDim2.fromOffset(-value, 0)
			end),
			BackgroundTransparency = 1,
			ZIndex = Config.ZIndex,
		}, {
			Label = createLabel("Label", labelRef.value, UDim2.fromScale(0, 0)),

			-- Repeat right after the gap, so the loop is seamless
			Repeat = Roact.createElement("Frame", {
				Size = UDim2.fromScale(1, 1),
				Position = loopWidth:map(function(value)
					return UDim2.fromOffset(value, 0)
				end),
				BackgroundTransparency = 1,
				Visible = loopWidth:map(function(value)
					return value > 0
				end),
				ZIndex = Config.ZIndex,
			}, {
				Label = createLabel("Label", nil, UDim2.fromScale(0, 0)),
			}),
		}),
	})
end

NowPlaying = RoactHooks.new(Roact)(NowPlaying)
return NowPlaying
