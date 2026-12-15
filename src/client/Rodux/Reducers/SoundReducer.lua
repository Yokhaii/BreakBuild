local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rodux = require(ReplicatedStorage.Packages.Rodux)

local defaultState = {
	CurrentTrackId = nil, -- MusicData track id playing for this player (set by SoundController)
	Volumes = { MUSIC = 50, UI = 50, MISC = 50 }, -- 0-100 per sound category
	MusicMuted = false, -- Music turned off in the Settings music player
}

local SoundReducer = Rodux.createReducer(defaultState, {
	setCurrentTrack = function(state, action)
		return {
			CurrentTrackId = action.trackId,
			Volumes = state.Volumes,
			MusicMuted = state.MusicMuted,
		}
	end,

	setSoundSettings = function(state, action)
		local soundSettings = action.soundSettings
		return {
			CurrentTrackId = state.CurrentTrackId,
			Volumes = table.clone(soundSettings.Volumes),
			MusicMuted = soundSettings.MusicMuted == true,
		}
	end,
})

return SoundReducer
