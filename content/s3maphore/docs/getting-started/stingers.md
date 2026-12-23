+++
title = "Stingers"
description = "Short pieces of music for finding a place, gaining a level or completing a quest."
weight = 30

[extra]
api_docs = true
kind = "guide"
+++

A stinger is a short piece of music that something in the game sets off: a few notes when you walk into a town for the first time, a fanfare when you gain a level. You can add your own without writing anything.

## With folders

1. In your mod, make a folder `music`, in it a folder `stingers`, and in that one a folder named after what sets it off.
2. Put one or more songs in it.

```text
music/
    stingers/
        discovery/
            a-new-place.mp3
        levelup/
            fanfare.mp3
            another-fanfare.mp3
```

That is all. With several songs in a folder, a different one plays each time. Folders inside it only help you sort: every song in them counts.

These are the names:

| Folder | Plays when |
| --- | --- |
| `discovery` | You enter a place with a name for the first time. |
| `levelup` | You gain a level. |
| `queststarted` | A quest appears in your journal. |
| `questcompleted` | A quest is completed. |
| `combatwon` | A fight ends because the last enemy died. It does not play when you get away, or they do. |
| `bounty` | The price on your head goes up. |
| `promotion` | You join a faction, or rise in one. |

`level-up`, `level_up` and `Level Up` are the same as `levelup`.

## In the playlist window

Every folder is a playlist, under **Stingers** in the [playlist window](@/s3maphore/docs/getting-started/playlist-editor.md). There you can give it other songs, listen to them, switch it off, or add rules: one for discovery that only plays in Vivec, or one for winning a fight that only plays when you are nearly dead.

To make one there, press **New playlist**, and pick **As a short cue** for when it plays and what sets it off.

Its **Options** are:

| Option | What it does |
| --- | --- |
| Set off by | What it waits for. |
| With the music | *Plays over it* leaves the music on. *Plays instead* stops the music, plays the stinger, and then goes on with another song. |
| Not again for (seconds) | How long the same thing sets off nothing after it. |

When several could play, the one with the lowest number under **Importance** does.

**Stingers** in the settings switches all of them off. They are also off while music is.

## Good to know

- One that plays over the music cannot make the music quieter: the game has no way to do that. Pick something that stands out, or use *Plays instead*.
- One that plays over the music follows the volume of the *effects*, not of the music. Keep it to a few seconds: the game loads the whole file at once, and a long one makes it stutter.
- One that plays instead of the music ends early when a fight starts.
- The game has a tune of its own for the level-up window. The stinger comes after you close that window.
- There are always a few seconds between two stingers. One that comes too soon is left out, and is not played later.
- A place is what comes before the comma in its name. After *Balmora, Guild of Mages*, all of Balmora has been found. The wilderness has no name, so it sets off nothing.
- What you found is part of your saved game. In a game you began without stingers, the places you had been to already do not count as new.
- `combatwon` counts the fights that battle music plays for. With battle music off there are none.

## When it does not play

Open the **Add-ons** page of the playlist window and look for **Problems** at the top of the list. It names folders it does not know, such as `levlup`, folders without songs, and songs that are in `stingers` but in none of its folders.

Then open the stinger itself. The line under its name says what it is waiting for.

## In a playlist file

A stinger is a playlist with a `trigger`:

```lua
return {
    {
        id = 'my-mod/found-vivec',
        trigger = 'discovery',
        priority = PlaylistPriority.CellMatch,
        tracks = { 'my-mod/vivec.mp3' },
        condition = When.cellNameMatch { allowed = { 'vivec' } },
        stinger = { mode = 'replace', cooldown = 60 },
    },
}
```

See [Stingers](@/s3maphore/docs/playlist-authoring/specification.md#stingers) in the specification. Another mod can set off a trigger too, one of these or one of its own, with [`playStinger`](@/s3maphore/docs/api/interface.md#playback-control).
