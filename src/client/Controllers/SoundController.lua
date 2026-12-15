--[[
	SoundController.lua
	The game's audio on the client, on top of the sound module (Packages.Sound, controller "SoundCtrl"):
	  - background music: on join, asks the server for its playlist and current track
	    (AudioService:GetMusicState) and starts that track FROM THE BEGINNING, then walks
	    through its own copy of the playlist (reshuffled when it ends). Previous / Next in the
	    Settings music player move through that copy. A track that doesn't load is skipped.
	  - sound settings: Music / UI / Misc volumes and music on/off, applied to the sound module
	    and saved through AudioService (PlayerData.Settings.Sound).
	State for the UI is in SoundReducer. See .claude/sound-system-instructions.md.
]]

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local StarterPlayer = game:GetService("StarterPlayer")

-- Knit packages
local Knit = require(ReplicatedStorage.Packages.Knit)

-- Data
local MusicData = require(ReplicatedStorage.Shared.Data.MusicData)

-- Rodux
local Client = StarterPlayer.StarterPlayerScripts.Client
local Store = require(Client.Rodux.Store)
local SoundActions = require(Client.Rodux.Actions.SoundActions)

-- SoundController
local SoundController = Knit.CreateController({
	Name = "SoundController",
})

-- Constants
-- A skip waits for the previous track's fade out (the sound module stops it when its fade ends)
local SKIP_COOLDOWN = MusicData.FadeTime + 0.1
-- Settings are saved once the player stops changing them for this long
local SAVE_DELAY = 1
-- A track still not loaded after this long is skipped (moderated / missing audio)
local LOAD_TIMEOUT = 15

-- Private variables
local SoundCtrl
local AudioService
local random = Random.new()

local playlist = {} -- track ids this player walks through
local playlistIndex = 0
local currentSound -- sound module object of the track playing
local trackConnections = {}
local playToken = 0
local lastSkipAt = 0

local soundSettings = {
	Volumes = { MUSIC = 50, UI = 50, MISC = 50 },
	MusicMuted = false,
}
local saveToken = 0

--|| Private Functions ||--

local function stopCurrentTrack()
	for _, connection in ipairs(trackConnections) do
		connection:Disconnect()
	end
	table.clear(trackConnections)

	if currentSound then
		currentSound:stop()
		currentSound = nil
	end
end

local playIndex

local function onTrackFinished(token: number)
	task.delay(MusicData.TrackGap, function()
		if token == playToken then
			playIndex(playlistIndex + 1)
		end
	end)
end

local function playTrack(trackId: string)
	stopCurrentTrack()
	playToken += 1
	local token = playToken

	local soundName = MusicData.GetSoundName(trackId)
	-- SoundService: the parent the sound module preloads music under, so its preloaded sound is reused
	local sound = SoundCtrl:GetOrCreateSound(soundName, SoundService)
	if not sound then return end
	sound:preload()
	currentSound = sound

	SoundCtrl:PlaySound(soundName, SoundService)

	local soundInstance = sound.sound
	task.delay(LOAD_TIMEOUT, function()
		if token == playToken and not soundInstance.IsLoaded then
			warn("[SoundController] Music track did not load, skipping:", trackId, soundInstance.SoundId)
			playIndex(playlistIndex + 1)
		end
	end)

	table.insert(trackConnections, sound.finished:Connect(function()
		onTrackFinished(token)
	end))

	Store:dispatch(SoundActions.setCurrentTrack(trackId))
end

-- Play playlist[index] from the start, wrapping around (a new shuffle after the last track)
function playIndex(index: number)
	if index > #playlist then
		playlist = MusicData.BuildPlaylist(random, playlist[#playlist])
		index = 1
	elseif index < 1 then
		index = #playlist
	end

	playlistIndex = index
	playTrack(playlist[index])
end

-- Start with the server's current track, from its beginning
local function startMusic(musicState)
	if not musicState or #musicState.Playlist == 0 then
		playlist = MusicData.BuildPlaylist(random)
		playIndex(1)
		return
	end

	playlist = table.clone(musicState.Playlist)
	playIndex(musicState.Index)
end

local function skip(direction: number)
	if #playlist == 0 or os.clock() - lastSkipAt < SKIP_COOLDOWN then return end
	lastSkipAt = os.clock()

	playIndex(playlistIndex + direction)
end

local function scheduleSave()
	saveToken += 1
	local token = saveToken

	task.delay(SAVE_DELAY, function()
		if token ~= saveToken then return end
		AudioService:SetSoundSettings(soundSettings)
			:andThen(function(result)
				if result and not result.success then
					warn("[SoundController] Settings not saved:", result.reason)
				end
			end)
			:catch(function(err)
				warn("[SoundController] Failed to save settings:", err)
			end)
	end)
end

local function applySettings()
	for category, volume in pairs(soundSettings.Volumes) do
		SoundCtrl:SetGlobalVolume(category, volume)
	end
	if soundSettings.MusicMuted then
		SoundCtrl:MuteMusic()
	end
	Store:dispatch(SoundActions.setSoundSettings(soundSettings))
end

--|| Public Functions ||--

function SoundController:NextTrack()
	skip(1)
end

function SoundController:PreviousTrack()
	skip(-1)
end

-- category: "MUSIC" | "UI" | "MISC" (the sound module's GlobalVolume keys), volume 0-100
function SoundController:SetVolume(category: string, volume: number)
	if soundSettings.Volumes[category] == nil then return end

	volume = math.clamp(math.round(volume), 0, 100)
	if soundSettings.Volumes[category] == volume then return end

	soundSettings.Volumes[category] = volume
	SoundCtrl:SetGlobalVolume(category, volume)
	if category == "MUSIC" and soundSettings.MusicMuted then
		-- SetGlobalVolume sets the music volume back up: keep it silent while turned off
		SoundCtrl:SetCategoryVolume(SoundCtrl.Categories.MUSIC, 0)
	end

	Store:dispatch(SoundActions.setSoundSettings(soundSettings))
	scheduleSave()
end

-- Music off keeps the track running silently (it keeps moving through the playlist)
function SoundController:SetMusicMuted(muted: boolean)
	if soundSettings.MusicMuted == muted then return end

	soundSettings.MusicMuted = muted
	if muted then
		SoundCtrl:MuteMusic()
	else
		SoundCtrl:UnmuteMusic()
	end

	Store:dispatch(SoundActions.setSoundSettings(soundSettings))
	scheduleSave()
end

function SoundController:ToggleMusic()
	self:SetMusicMuted(not soundSettings.MusicMuted)
end

--|| Initialization ||--

function SoundController:KnitStart()
	SoundCtrl = Knit.GetController("SoundCtrl")
	AudioService = Knit.GetService("AudioService")

	-- Settings first, so a muted player never hears the first notes
	AudioService:GetSoundSettings()
		:andThen(function(savedSettings)
			if savedSettings then
				soundSettings = {
					Volumes = table.clone(savedSettings.Volumes),
					MusicMuted = savedSettings.MusicMuted == true,
				}
			end
			applySettings()
			return AudioService:GetMusicState()
		end)
		:andThen(startMusic)
		:catch(function(err)
			warn("[SoundController] Failed to start the music:", err)
		end)
end

return SoundController
