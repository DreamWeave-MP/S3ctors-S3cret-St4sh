+++
title = "Music for a Region or Place"
description = "Give a region or a place its own music by naming a folder, or in OpenMW-CS."
weight = 17

[extra]
api_docs = true
kind = "guide"
+++

There are two ways to do this, and neither needs a playlist file. Naming a folder is all a player needs. A mod can use a sound record instead, which leaves the folder's name to you and lets several regions share one.

Either way, S3maphore makes ordinary playlists. Press `F6` in game to find them by the name of the region or folder, and to change when they play, their songs and their importance.

## Name a folder

Make a folder in `Music/Regions` or `Music/Cells`, named after where its songs should play:

```text
Music/
  Regions/
    West Gash/
      first song.mp3
      second song.mp3
      Night/
        quiet song.mp3
      Combat/
        fight song.mp3
  Cells/
    Balmora, Guild of Mages/
      guild song.mp3
```

- **Regions** takes a region's name or its ID, and the word *Region* at the end can be left out. Leave out what a file name cannot have, such as `:`. An underscore counts as a space.
- **Cells** takes the exact name of one place, as the map or the door says it. `Balmora` is the streets of Balmora, and not the houses in it. A place with a `:` or `/` in its name cannot be a folder: make a playlist for it with **New playlist** in the `F6` window.

Songs in a folder called `Day`, `Night` or `Combat` play from six in the morning until eight in the evening, during the night, and in battle. Songs right in the folder play whenever there are none for the time of day. Without a `Combat` folder, battles sound as they did before. All of these are optional, and folders of any other name only sort your songs.

## Name a sound in OpenMW-CS

A region has a list of sounds that it plays now and then, such as wind and birds. S3maphore looks there for sounds whose ID starts with `s3m_score_`. The rest of the ID is the name of a folder in `Music`. No sound is ever played for it.

1. Put your songs in a folder of their own, such as `Music/westgash`. It can have `Day`, `Night` and `Combat` folders in it too.
2. Load `S3maphore.esp` along with your mod. Under **Assets**, open **Sounds**, right-click `s3m_score_template` and choose **Clone Record**. Name the copy `s3m_score_westgash`.
3. Under **World**, open **Regions**, right-click the region and choose **Edit Record**. In its **Sounds** table, choose **Add new row**, and pick your sound as **Sound Name**.
4. Leave **Chance** at `0`.
5. Save, and start the game.

| Field | What to enter |
| --- | --- |
| Sound ID | `s3m_score_` and the name of the folder. Write a space as a space or as `_`. |
| Sound File | Nothing. If the folder's name does not fit in the ID, write it here instead, such as `my mod/music for the west gash`. |
| Volume | `0`, as in the template. |
| Chance, in the region | `0`. With any other number, the game sometimes picks the score instead of a real sound, and plays silence. |

A region's list takes IDs of up to 32 characters, which leaves 22 for the folder's name.

**Verify** in OpenMW-CS says that the sound file is missing. That is as it should be, and does no harm.

The name can also be that of a playlist, such as `my mod/moors`. The region then plays the songs of that playlist.

Your mod does not have to depend on S3maphore. Make the sound record yourself instead of copying the template, and it does nothing for players without it.

### Several regions, or several scores

Add the same sound to as many regions as you like. They share one playlist.

A region with several scores plays the songs of all of them, mixed. That goes for folders in `Music/Regions` too, so a player can add to the music of a mod. How often each song plays does not depend on the **Chance**, which has to be `0`.

### When two mods change a region

The game uses a region as the last mod in the load order has it, with its whole list of sounds. If another mod changes the same region after yours, your score is gone, and S3maphore reports that your sound is in no region. Load yours later, or use a folder in `Music/Regions`, which no other mod can replace.

## What plays first

| Music | Number |
| --- | ---: |
| Battles in a place from `Music/Cells` | `160` |
| Battles in a region | `199` |
| A place from `Music/Cells` | `499` |
| A region | `890` |

The lowest number that matches the moment plays. Day and night songs have a number just below that of the songs around them. So a region's music plays instead of what comes with S3maphore for that region, and a town, a tomb or a tavern with music of its own still has it. Behind a door that leads outside, the music of the region goes on when nothing else belongs there. The battle music of a region plays instead of the game's own, but not instead of what a music pack has for certain enemies or places. [Priority](@/s3maphore/docs/playlist-authoring/priority.md) has the numbers of everything else.

If a playlist file has a playlist called `regions/...` or `cells/...`, the folder of that name belongs to it, and nothing is made of it here.

## When it does not play

S3maphore says so on screen when something is wrong with a name. `F6`, **Add-ons**, **Problems** has the details, and so does `openmw.log`:

- a folder for a region or place that does not exist, with the region it was probably meant for
- songs that are right in `Music/Regions` or `Music/Cells`, and not in a folder there
- a score sound with no songs, with the folder or playlist it was probably meant for
- a score sound that is in no region
- a chance that is not `0`
