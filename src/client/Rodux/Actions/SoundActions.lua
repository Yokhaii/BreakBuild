local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rodux = require(ReplicatedStorage.Packages.Rodux)

local SoundActions = {}

-- Set the music track playing for this player (MusicData id, nil = none yet)
SoundActions.setCurrentTrack = Rodux.makeActionCreator("setCurrentTrack", function(trackId)
	return {
		trackId = trackId,
	}
end)

-- Set the player's sound settings ({ Volumes = { MUSIC, UI, MISC }, MusicMuted })
SoundActions.setSoundSettings = Rodux.makeActionCreator("setSoundSettings", function(soundSettings)
	return {
		soundSettings = soundSettings,
	}
end)

return SoundActions
