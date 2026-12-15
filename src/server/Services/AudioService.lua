--[=[
	AudioService
	Server side of the game's audio (see .claude/sound-system-instructions.md):
	  - the music playlist: the server picks the order (MusicData.BuildPlaylist) and moves
	    through it. It only says which track is current: a joining client starts that track
	    from its beginning, then plays on by itself (SoundController)
	  - each player's sound settings (volumes, music on/off), saved in PlayerData.Settings.Sound
	The sounds themselves only play on the clients (SoundController + Packages.Sound).
]=]

local Knit = require(game:GetService("ReplicatedStorage").Packages.Knit)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MusicData = require(ReplicatedStorage.Shared.Data.MusicData)

-- Services (to be initialized)
local DataService

local AudioService = Knit.CreateService({
	Name = "AudioService",
	Client = {},
})

-- Constants
local VOLUME_CATEGORIES = { "MUSIC", "UI", "MISC" }

-- Private variables
local random = Random.new()
local musicState = {
	Playlist = {}, -- track ids, in play order
	Index = 0, -- current track in Playlist
}

--|| Music ||--

local function nextTrack()
	if musicState.Index >= #musicState.Playlist then
		local lastTrackId = musicState.Playlist[#musicState.Playlist]
		musicState.Playlist = MusicData.BuildPlaylist(random, lastTrackId)
		musicState.Index = 0
	end

	musicState.Index += 1

	local track = MusicData.GetTrack(musicState.Playlist[musicState.Index])
	return track and track.duration or 0
end

--|| Sound Settings ||--

local function isValidVolume(volume): boolean
	return type(volume) == "number" and volume == volume and volume >= 0 and volume <= 100
end

function AudioService:GetSoundSettings(player: Player)
	local playerData = DataService:GetData(player)
	return playerData and playerData.Settings.Sound or nil
end

function AudioService:SetSoundSettings(player: Player, settings)
	local playerData = DataService:GetData(player)
	if not playerData then
		return { success = false, reason = "Data not loaded" }
	end

	if type(settings) ~= "table" or type(settings.Volumes) ~= "table" or type(settings.MusicMuted) ~= "boolean" then
		return { success = false, reason = "Invalid settings" }
	end
	for _, category in ipairs(VOLUME_CATEGORIES) do
		if not isValidVolume(settings.Volumes[category]) then
			return { success = false, reason = "Invalid volume" }
		end
	end

	local soundSettings = playerData.Settings.Sound
	for _, category in ipairs(VOLUME_CATEGORIES) do
		soundSettings.Volumes[category] = math.round(settings.Volumes[category])
	end
	soundSettings.MusicMuted = settings.MusicMuted

	return { success = true }
end

--|| Client Functions ||--

function AudioService.Client:GetMusicState()
	return musicState
end

function AudioService.Client:GetSoundSettings(player: Player)
	return self.Server:GetSoundSettings(player)
end

function AudioService.Client:SetSoundSettings(player: Player, settings)
	return self.Server:SetSoundSettings(player, settings)
end

--|| KnitStart ||--

function AudioService:KnitStart()
	DataService = Knit.GetService("DataService")

	task.spawn(function()
		while true do
			local duration = nextTrack()
			task.wait(duration + MusicData.TrackGap)
		end
	end)
end

return AudioService
