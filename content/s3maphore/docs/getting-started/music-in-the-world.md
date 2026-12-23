+++
title = "Music in the World"
description = "Have a bard, a gramophone or a shrine play music that you hear from where it stands."
weight = 18

[extra]
api_docs = true
kind = "guide"
+++

A bard in the corner, a gramophone on a shelf, a choir behind an altar: any object can play songs that come from where it is. They get louder as you walk up to it, and S3maphore keeps its own music quiet while you are near.

There is nothing to write. You need your songs in a folder, and either OpenMW-CS or the ID of something that is already in the game.

## Place a speaker

A speaker is a marker that only OpenMW-CS shows. In game it cannot be seen, touched or bumped into.

1. Put your songs in a folder inside `Data Files/Music`, for example `Music/tavern band`.
2. In OpenMW-CS, open a plugin that has `S3maphore.esp` as a master, and find the activator `s3m_speaker`.
3. Clone it. The new ID has to start with `s3m_speaker_`, such as `s3m_speaker_tavern`.
4. Set its **Name** to the name of your folder: `tavern band`.
5. Place it where the music should come from.

Place the same speaker in as many rooms as you like. For other songs, make another one.

The name can also be a [playlist](@/s3maphore/docs/getting-started/playlist-editor.md), by its ID or by the name the playlist window shows. The speaker then plays the songs of that playlist, in its order, and changes along when you edit it. Whether the playlist's own rule is true does not matter, so a playlist whose importance is *Never plays by itself* does well for this. A playlist that is off plays nowhere.

If a playlist and a folder have the same name, the playlist is used.

### How far it is heard

A speaker starts to play when you are 1200 units away, about a seventh of the width of an outdoor cell. It stops at 1800 units. Change the **scale** of a placed speaker to change that: at 0.5 it is half as far, and at 2 twice.

The scale changes where the music starts and stops, not how loud it is.

## Let something that is there play

Make a folder in `Music/world` and name it after the ID of an object, and every object with that ID plays the songs in it:

```text
Music/
  world/
    ex_my_gramophone/
      first song.mp3
      second song.mp3
    dulnea ralaal/
      drinking song.ogg
```

This works for people, creatures, activators, statics, lights, containers and items, and it needs no plugin at all. It is by ID, not by the name you see in game. The songs are shuffled. They are heard as far as those of a speaker at scale 1, however large the object is.

A speaker can have a folder like this too. Its name is not looked at then.

## What happens to the other music

While you are near, a playlist called **Music in the World** wins. It has no songs: it [keeps the music quiet](@/s3maphore/docs/playlist-authoring/specification.md#silence-on-purpose). The song that was playing fades out, and the object starts after that.

- In a fight, the battle music plays, and the object is silent until it is over.
- The same goes for any playlist that is more important, and for songs you listen to in the playlist window.
- Turn off **Music in the World** in the playlist window (`F6`) to turn all of this off.

For a playlist of your own there is the rule *Something nearby plays music*, or `When.nearWorldMusic()` in a file. If such a playlist wins, its own songs play and the object is silent, unless you turn on **Stay silent** for it.

At most two objects play at once, those nearest to you.

## Good to know

- **Restart the game after adding songs.** OpenMW looks for new files only when it starts.
- **The Voice slider sets the volume**, not the Music slider. S3maphore cannot change how loud a song is, so make your files about as loud as each other.
- **Walls do not muffle it.** Only distance counts. In a house with several floors, use a smaller scale.
- **A song starts from the beginning** each time you come back, after a fight and after loading. The next one in the list is up then.
- **It stops all at once** when you walk out of range. Little is left to be heard at that distance.
- **People move their lips to the music**, and do not greet you while they play. If they have something else to say, the song ends and the next one follows.
- **The dead do not play**, and neither does something that you picked up.
- **Things that a script switches on or off** start and stop with it, so a quest can repair a gramophone.
- **Stereo files work**, and get quieter with distance like mono ones. Mono is enough for something that plays from one spot.

### Why the Voice slider?

OpenMW reads a song for a normal 3D sound as a whole before it starts. For three minutes of music that stops the game for a fifth of a second and takes about 40 MB. Voices are read bit by bit while they play, so S3maphore plays the songs as those.

## When it stays silent

S3maphore says on screen when something is wrong. Press `F6` and open **Add-ons** to read what. It names the speaker or folder, and one of these:

| What it says | What to do |
| --- | --- |
| It has no name | Fill in the **Name** of the speaker. |
| Only a copy plays | Clone `s3m_speaker` rather than changing it, and begin the new ID with `s3m_speaker_`. |
| There is no playlist and no folder called that | Check the spelling. The folder has to be right inside `Music`, or be written with the folders before it: `my mod/tavern band`. |
| There are no songs in it | Put `.mp3`, `.ogg`, `.flac`, `.opus` or `.wav` files in it. |
| Nothing in the game has the ID | A folder in `Music/world` has a typo in its name, or its plugin is not loaded. |
| Songs right in this folder are not played | Move them from `Music/world` into a folder named after an ID. |
| It cannot play a song | The files are broken, or of a kind that OpenMW cannot read. |

If nothing is wrong and you still hear nothing, look at the Voice slider, and at whether you are in a fight.
