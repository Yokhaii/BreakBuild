================================================================================
                    SOUND SYSTEM ARCHITECTURE
                    Break & Build - Roblox Game
================================================================================

This document explains how music and sounds work: the sound module package,
the shared server music, the Settings sound section, and how to add tracks.

================================================================================
1. OVERVIEW
================================================================================

  - Every sound plays on the CLIENT through the sound module package
    (Packages.Sound, wally "release/sound-module"). It is required in both init
    scripts like Packages.Animation and creates its own Knit service "SoundServ"
    and controller "SoundCtrl". We don't edit it (Packages/_Index is rewritten by
    wally install); SoundController wraps it.
  - Three categories, from the sound name prefix in Shared.Data.Sounds:
      UI_     2D interface sounds (parent PlayerGui)
      MUSIC_  background music (2D, parent SoundService)
      other   Misc: 3D sounds in the world
    Each category has a player volume 0-100 (SoundCtrl.GlobalVolume, keys MUSIC / UI / MISC).
  - MUSIC: the server owns the playlist (AudioService) and only says which track is
    CURRENT. A joining client starts that track FROM ITS BEGINNING (never in the middle),
    then plays on by itself through its own copy of the playlist; Previous / Next move
    through that copy. No time sync between players.
    Later: the server may force one track for everyone (not skippable); not built yet.

================================================================================
2. KEY FILES
================================================================================

SHARED:
  src/shared/Data/MusicData.lua   tracks (id, soundId, composer, title, copyright, duration,
                                  disabled?, image?), ComposerImages, GetImage, Groups, Recorder, Website, Volume, FadeTime, TrackGap,
                                  BuildPlaylist(random, avoidFirstId), GetTrack, GetSoundName
  src/shared/Data/Sounds.lua      the sound module's list: Name = { Id, Volume, FadeTime, ... }
                                  (MUSIC_<id> entries are generated from MusicData)

SERVER:
  src/server/Services/AudioService.lua
    - playlist loop: next track, wait duration + TrackGap (only to know the current track)
    - sound settings: PlayerData.Settings.Sound = { Volumes = { MUSIC, UI, MISC }, MusicMuted }
    - Client: GetMusicState, GetSoundSettings, SetSoundSettings(settings) (validated)

CLIENT:
  src/client/Controllers/SoundController.lua
    - loads the settings, applies them (SetGlobalVolume, MuteMusic), THEN starts the music:
      GetMusicState -> server playlist + current index, plays that track from 0
    - own copy of the playlist: next track when one ends (+ TrackGap), reshuffled after the
      last one; NextTrack / PreviousTrack (wraps to the end before the first)
    - a track still not loaded after 15s is skipped
    - music sounds use parent SoundService (the module preloads them there: no duplicates)
    - SetVolume(category, 0-100), SetMusicMuted / ToggleMusic, saved after 1s without change
    - Music off = MuteMusic (the track keeps running silently)
  src/client/Controllers/SettingsController.lua
    - TopBarPlus icon (Shared.TopBarPlus.Icon, Roblox gear texture) opens / closes
      CurrentFrame "Settings", kept selected while the frame is open
  src/client/Rodux/Reducers/SoundReducer.lua (+ Actions/SoundActions.lua)
    { CurrentTrackId, Volumes = { MUSIC, UI, MISC }, MusicMuted }

  UI:
  src/client/Roact/Applications/Settings/                 (CurrentFrame == "Settings")
    Components/SoundSettings   first section, always at the top:
      music card: MUSIC, composer, title, "Recorded, produced and published by: Gregor
      Quendel", composer image (MusicData.GetImage, cropped portrait), small ◀ / ▶ buttons,
      the track's copyright line, www.classicals.de
      (read-only TextBox: Roblox can't open outside links, players can select + copy it)
      volume card: Music (+ ON/OFF), UI, Misc sliders
    Components/VolumeSlider    label + draggable slider + value + optional toggle
  src/client/Roact/Applications/HUD/Components/NowPlaying/
    bottom left "♪ title · composer", marquee scroll (with a pause) when too long

================================================================================
3. PLAYLIST RULES
================================================================================

  MusicData.BuildPlaylist shuffles UNITS: each group in MusicData.Groups is one unit
  (its tracks stay together, in order), every other track is a unit of its own.
  Groups = { { "Arabesque1", "Arabesque2" } }: Debussy's Arabesque No. 1 is always
  followed by No. 2. When a playlist ends a new one is built; the track that just
  played is kept away from the start of the new one.

================================================================================
4. ADDING A MUSIC TRACK
================================================================================

  1. Put the track in Sounds/Musics/<Classicals.de - Composer - Song>/ with its mp3
     (folder name format: "Classicals.de - <Surname>[, <Name>] - <Song>")
  2. python3 Sounds/upload_music.py   (uploads every mp3 not yet in Sounds/sound_assets.txt,
     as Audio, with the 3DModel/.env key, and appends "<file stem>=<assetId>")
     Roblox refuses audio longer than 7 minutes ("Audio duration too long"): cut it first.
     Then check moderation (GET apis.roblox.com/assets/v1/assets/<id>?readMask=moderationResult):
     a Rejected upload fails in game ("Asset is not approved for the requester"); mark the
     track disabled = true. Rejected on 2026-12-15 (likely audio copyright matching):
     Nocturne, Arabesque No. 2, Clair de Lune, Pavane.
  3. Add an entry to MusicData.Tracks: id, soundId, composer (full name), title (full song
     name), copyright (the "Classicals.de © 20xx" line of its licence file), duration
     (afinfo <file> | grep duration, in seconds)
  4. If it must play right after another track, add them to MusicData.Groups
  5. Image: one per COMPOSER (MusicData.ComposerImages[composer]; tracks of the same
     composer share it, a track can override with `image`). New composer: resize its jpg
     to 512px max into Sounds/Images/<Surname>.jpg, serve that folder with
     python3 -m http.server 8765 --bind 127.0.0.1 and upload it with the Studio MCP
     upload_image using http://127.0.0.1:8765/<Surname>.jpg (NOT localhost: it resolves
     to IPv6 and fails), then add the id to ComposerImages and Sounds/sound_assets.txt
  Nothing else: Sounds.lua and both playlists pick it up.

================================================================================
5. ADDING A UI / MISC SOUND
================================================================================

  Add it to Shared.Data.Sounds by hand: UI_Click = { Id = "123", Volume = 0.5 }.
  UI: SoundCtrl:PlaySound("UI_Click"). Misc (3D): SoundCtrl:PlaySound("Hit", part) on the
  client, or SoundServ:PlaySoundInRange / PlaySound(name, part) from the server.
  The Settings UI / Misc volumes already apply to them.

================================================================================
END OF DOCUMENT
================================================================================
