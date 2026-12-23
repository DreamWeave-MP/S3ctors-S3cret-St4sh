+++
title = "Music Markers"
description = "Give a town, an inn or a cave its own music from OpenMW-CS, without writing any code."
weight = 12

[extra]
api_docs = true
kind = "guide"
+++

A music marker is an invisible object you place in the world. Near it, the music you chose plays. You need OpenMW-CS, S3maphore, and a few songs. You do not write anything but names.

This page gives Balmora its own music. Use any other place and name the same way.

## 1. Put the songs in a folder

Your mod is a folder of its own. Make a folder called `music` in it, and one called `Balmora` in that. Put your songs in there:

```text
My Balmora Music/
    music/
        Balmora/
            Morning at the Odai.mp3
            Silt Strider.ogg
```

MP3, Ogg, Opus, FLAC and WAV all work. Add `My Balmora Music` to your data directories in the OpenMW launcher, so that both the game and OpenMW-CS find it.

## 2. Make an addon

1. Open OpenMW-CS and choose **Create A New Addon**.
2. Tick `Morrowind.esm` and `S3maphore.esp`, give the addon a name, and create it.

## 3. Make your marker

1. Open **World → Objects**. The markers are in this long list. To see only them, type this into the filter above it: `!string("ID", "s3m_marker.*")`
2. Pick the one of the right size:

| Marker | Reaches | Good for |
| --- | --- | --- |
| `s3m_marker_small` | 1024 units | A house, a shrine, a camp |
| `s3m_marker_medium` | 2048 units | A few houses, a large ruin |
| `s3m_marker_large` | 4096 units | A village, or a part of a town |
| `s3m_marker_huge` | 8192 units, the length of a map square | A town |

3. Right-click it and choose **Clone Record**. Keep the start of the ID and add something of your own: `s3m_marker_large_balmora`.
4. In the **Name** column of your clone, type the name of the folder: `Balmora`.

**Clone them, don't change them.** Leave the four markers that come with S3maphore as they are, and don't place them. S3maphore knows a marker by how its ID starts, and knows its music by its Name. The four have no Name, so they do nothing.

## 4. Place it

1. Open **World → Cells**, right-click the cell of Balmora (`#-3 -2`) and choose **View**.
2. Drag your marker from the list of objects into the scene, to the middle of town. In OpenMW-CS it looks like a small marker. In the game nobody can see it, bump into it or click on it.
3. To make it reach farther or less far, scale it. At a scale of 2 a marker reaches twice as far, and at 0.5 half as far.
4. Save.

One marker is a circle. Place more of the same marker for a place that is long or oddly shaped: together they are one place. Clones of different sizes also make one place when they have the same Name.

## 5. Listen

Tick your addon in the launcher, start the game, and walk into Balmora. Music that already plays finishes its song first. To hear a change at once, press `F8` to skip the song, or press `F6` and switch off **Finish the song first** in the settings.

Press `F6` in Balmora to see your playlist in the list, called *Balmora*. Players can change it there like any other.

## Night, battle, and the middle of town

Folders inside of your music folder have a meaning. All of them are optional:

| Folder | Plays |
| --- | --- |
| `music/Balmora/` | Whenever none of the others do |
| `music/Balmora/combat/` | In a fight, as long as you are in Balmora |
| `music/Balmora/inner/` | In the inner half of a marker's circle |
| `music/Balmora/outer/` | In the outer half |
| `music/Balmora/day/` | From 6 in the morning to 8 in the evening |
| `music/Balmora/night/` | From 8 in the evening to 6 in the morning |

When more than one fits, the first in this order that has songs plays: `inner`, `outer`, `day`, `night`, and then the songs right in the folder. With only `inner` and `night`, the middle of town keeps its own music after dark, and the rest of town changes to its night songs.

A folder with any other name, such as `music/Balmora/Album one/`, only helps you sort. Its songs play with the ones right in the folder.

## Music that is already there

The Name can also be a playlist, exactly as it is called in the `F6` window: type `Explore`, and the game's own exploration music plays around your marker. A battle playlist plays there when you fight. Give your own music folders names that no playlist has, because a playlist of the same name can win over the folder.

## Which marker wins

- Only one place plays at a time. Where markers overlap it is the smallest one, so an inn in a town can have its own music. Of two that are the same size, it is the nearest.
- You leave a place a little farther out than you enter it, so that the music does not jump back and forth at the edge.
- Outdoors only the map counts, not the height: someone who flies over Balmora hears Balmora.
- Outdoors no marker reaches farther than 8192 units, however large you make it.
- Indoors a marker is for the whole cell. With several in one cell, such as one on each floor, the one that reaches you plays, or else the nearest. Height counts here.
- The houses in Balmora are cells of their own. Place your marker in those that should have the same music.
- A marker's music comes before the playlists for regions, cities and exact cells. See [Playlist Priority](@/s3maphore/docs/playlist-authoring/priority.md).

## When nothing plays

Start the game, press `F6` and open **Add-ons**. Under **Problems**, at the top of the list, S3maphore names every marker it cannot use and says what is wrong. These are the usual ones:

| What you see | What to do |
| --- | --- |
| It has no Name | Type one into the Name column of your clone. |
| The ID must start with... | Give your clone an ID such as `s3m_marker_large_balmora`. |
| There are no songs in the folder | Compare the Name with the folder, letter by letter, and check that the folder with `music` in it is one of your data directories. |
| None of the songs in the playlist are installed | The Name is a playlist for music from another mod. Install that music, or use another playlist or a folder. |
| It was placed without a Name | You placed one of the four markers that come with S3maphore. Place your clone instead. |
| The songs in day and night leave no time for the others | Move the songs that are right in the folder into `day` or `night`. |

If your marker is not mentioned at all, check that your addon is ticked in the launcher.

## For your own playlists

Any playlist can play near a marker. In the `F6` window, add the rule **You are near the music marker...** and choose one. In a playlist file, write `When.musicMarker { 'Balmora' }`. A marker that a playlist asks for needs no folder. See [Location and Time Rules](@/s3maphore/docs/api/rules/location.md#musicmarker).
