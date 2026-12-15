--[=[
	Sounds
	Sound list read by the sound module (Packages.Sound): SoundName = { Id, Volume, ... }.
	The name prefix sets the category: UI_ (2D interface), MUSIC_ (background music),
	anything else is Misc (3D sounds in the world).
	Music entries are built from MusicData. See .claude/sound-system-instructions.md.
]=]

local MusicData = require(script.Parent.MusicData)

local Sounds = {}

for _, track in ipairs(MusicData.Tracks) do
	if not track.disabled then
		Sounds[MusicData.GetSoundName(track.id)] = {
			Id = track.soundId,
			Volume = MusicData.Volume,
			FadeTime = MusicData.FadeTime,
		}
	end
end

return Sounds
