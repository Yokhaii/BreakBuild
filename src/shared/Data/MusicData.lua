--[=[
	MusicData
	Background music tracks (Sounds/Musics, uploaded with Sounds/upload_music.py,
	ids in Sounds/sound_assets.txt). See .claude/sound-system-instructions.md.

	Track fields:
		id        (string)  -- unique key, also used for the sound name (MUSIC_<id>)
		soundId   (string)  -- Roblox audio asset id (number only)
		composer  (string)
		title     (string)  -- full song name shown in the Settings music player
		copyright (string)  -- copyright line from the track's licence file
		duration  (number)  -- seconds, used by the server to move to the next track
		disabled  (boolean?) -- left out of every playlist (e.g. upload rejected by Roblox moderation)
		image     (string?)  -- image id for this track only; default: ComposerImages[composer]

	Groups: tracks that always play together in this order. Everything else is shuffled.
]=]

local MusicData = {}

MusicData.Recorder = "Gregor Quendel"
MusicData.Website = "www.classicals.de"

-- Base volume of every track (the player's Music volume multiplies it)
MusicData.Volume = 0.1
-- Fade in/out when a track starts or stops (seconds)
MusicData.FadeTime = 1
-- Silence between two tracks (seconds)
MusicData.TrackGap = 2

MusicData.Tracks = {
	{
		id = "Arabesque1",
		soundId = "107721108178692",
		composer = "Claude Debussy",
		title = "Arabesque No. 1 - L. 66",
		copyright = "Classicals.de © 2025",
		duration = 262.08,
	},
	{
		id = "Arabesque2",
		soundId = "75079323740176",
		disabled = true, -- upload rejected by Roblox moderation (2026-12-15)
		composer = "Claude Debussy",
		title = "Arabesque No. 2 - L. 66",
		copyright = "Classicals.de © 2025",
		duration = 199.32,
	},
	{
		id = "ClairDeLune",
		soundId = "106495532493412",
		disabled = true, -- upload rejected by Roblox moderation (2026-12-15)
		composer = "Claude Debussy",
		title = "Clair de Lune - L. 75 (Concert Grand Version)",
		copyright = "Classicals.de © 2025",
		duration = 270.91,
	},
	{
		id = "Nocturne",
		soundId = "108443222879608",
		disabled = true, -- upload rejected by Roblox moderation (2026-12-15)
		composer = "Frédéric Chopin",
		title = "Nocturne Op. 9, No. 2 in E-flat major",
		copyright = "Classicals.de © 2025",
		duration = 234.08,
	},
	{
		id = "Pavane",
		soundId = "96036511392272",
		disabled = true, -- upload rejected by Roblox moderation (2026-12-15)
		composer = "Maurice Ravel",
		title = "Pavane pour une infante défunte - M. 19",
		copyright = "Classicals.de © 2025",
		duration = 392.38,
	},
	{
		id = "CanonInD",
		soundId = "95251084941420",
		composer = "Johann Pachelbel",
		title = "Canon in D - P. 37 (Arranged for Music Box)",
		copyright = "Classicals.de © 2025",
		duration = 146.47,
	},
	{
		id = "Andantino",
		soundId = "120166468970520",
		composer = "Dionisio Aguado",
		title = "Andantino in A minor - Nuevo método para guitarra, Lección 19",
		copyright = "Classicals.de © 2025",
		duration = 102.35,
	},
	{
		id = "ThinkOfToday",
		soundId = "133849978869758",
		composer = "Jane Abbott",
		title = "Think of Today (Arranged for Piano)",
		copyright = "Classicals.de © 2026",
		duration = 113.35,
	},
}

-- Image shown in the Settings music player, per composer (image ids, number only).
-- Sources: Sounds/Images (resized from the jpg in each track folder), ids in Sounds/sound_assets.txt
MusicData.ComposerImages = {
	["Claude Debussy"] = "137999061582069",
	["Frédéric Chopin"] = "129590566588240",
	["Maurice Ravel"] = "91639102623767",
	["Johann Pachelbel"] = "101914993169065",
	["Dionisio Aguado"] = "139828148716342",
	["Jane Abbott"] = "78688055496835",
}

MusicData.Groups = {
	{ "Arabesque1", "Arabesque2" },
}

local tracksById = {}
for _, track in ipairs(MusicData.Tracks) do
	tracksById[track.id] = track
end

function MusicData.GetTrack(trackId: string?)
	return trackId and tracksById[trackId] or nil
end

-- Image id of a track (its own image, else its composer's), nil if none
function MusicData.GetImage(track): string?
	if not track then return nil end
	return track.image or MusicData.ComposerImages[track.composer]
end

-- Name of the track in Shared.Data.Sounds (the MUSIC_ prefix puts it in the sound module's Music category)
function MusicData.GetSoundName(trackId: string): string
	return "MUSIC_" .. trackId
end

function MusicData.IsEnabled(trackId: string): boolean
	local track = tracksById[trackId]
	return track ~= nil and not track.disabled
end

-- Shuffled array of every enabled track id. Group tracks stay next to each other, in group order.
-- avoidFirstId: track that just played, kept away from the start of the new playlist.
function MusicData.BuildPlaylist(random: Random, avoidFirstId: string?): { string }
	local grouped = {}
	local units = {}
	for _, group in ipairs(MusicData.Groups) do
		local unit = {}
		for _, trackId in ipairs(group) do
			grouped[trackId] = true
			if MusicData.IsEnabled(trackId) then
				table.insert(unit, trackId)
			end
		end
		if #unit > 0 then
			table.insert(units, unit)
		end
	end
	for _, track in ipairs(MusicData.Tracks) do
		if not grouped[track.id] and not track.disabled then
			table.insert(units, { track.id })
		end
	end

	for index = #units, 2, -1 do
		local swapIndex = random:NextInteger(1, index)
		units[index], units[swapIndex] = units[swapIndex], units[index]
	end

	if avoidFirstId and #units > 1 and table.find(units[1], avoidFirstId) then
		local swapIndex = random:NextInteger(2, #units)
		units[1], units[swapIndex] = units[swapIndex], units[1]
	end

	local playlist = {}
	for _, unit in ipairs(units) do
		for _, trackId in ipairs(unit) do
			table.insert(playlist, trackId)
		end
	end
	return playlist
end

return MusicData
