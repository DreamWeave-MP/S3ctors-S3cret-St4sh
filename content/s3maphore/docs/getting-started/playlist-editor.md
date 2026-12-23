+++
title = "The Playlist Editor"
description = "Change playlists, or make your own, without leaving the game."
weight = 15

[extra]
api_docs = true
kind = "guide"
+++

Press `F6` in game to open the playlist editor, and again to close it. S3maphore's settings page has a place to pick another key, or a controller button.

The two buttons at the very top switch between your playlists and the [add-ons](#add-ons).

The left side lists every playlist S3maphore knows. The buttons at the top switch between exploration, battle and special playlists, and the box below them searches by name. A fourth, *Missing*, appears when there are edits to playlists whose files are no longer installed. S3maphore keeps them, and they apply again when the file is back.

Pick a playlist to edit it on the right. Nothing changes until you press **Save**, and leaving unsaved work asks what to do with it.

## On and off

The **Playlist** button at the top switches a playlist on or off. A playlist that is off never plays.

## Conditions

A playlist plays when its conditions match. Each condition has a frame, and a group's frame goes around everything in the group. Click a condition to open it, change its values, replace it, negate it or remove it.

**+ Condition** adds one from a searchable list. **+ Group** adds a set of conditions of its own, so you can say "in a Dwemer ruin, and either at night or in combat". Click a group to choose whether all or any of its conditions have to match.

Most playlists that come with a mod decide when to play with their own Lua code. The editor cannot show that code as conditions. You can replace it with conditions, and **Use the playlist's own condition** or **Revert** brings it back.

## Tracks

**Add tracks** lists the files in your `Music` folders. Pick a file to add it, and pick it again to take it out. **Up** and **Down** change the order, which matters when the playlist does not shuffle. A track in red is not installed.

## Properties

| Property | What it does |
| --- | --- |
| Priority | The kind of playlist this is, such as *Region* or *Cell match*. When several playlists match, the one with the lowest number plays. An installed playlist can only use the kinds of its own category: see [priority](@/s3maphore/docs/playlist-authoring/priority.md). |
| Fine-tuning | Moves the playlist ahead of others with the same priority (`-1`, `-10`) or behind them (`+1`, `+10`). |
| Interruption | Whether other music can cut this playlist's track short. Rest the pointer on the mode to read what it does. |
| Fade out | How many seconds a track takes to fade when it is cut short. Empty uses the setting. |
| Shuffle tracks | Plays the tracks in a random order. |
| Repeat when all have played | Starts over after the last track. |
| Play one song, then turn off | Plays a single track, and then nothing until you load a saved game. |

## Add-ons

**Add-ons** lists the sets of playlists that are installed. Each says what it plays, which mod its music comes from, how many of its songs were found, and whether another set plays in the same places. Its switch turns all of its playlists on or off at once, and is part of your saved game.

If S3maphore could not use a playlist file, **Problems** is at the top of that list. It names the file and says what is wrong with it. Everything else still plays.

## Where edits are kept

Edits, new playlists and the on/off switch are part of your saved game. Save the game to keep them. Another character's saves are not affected, and playlist files are never changed.

**Revert** throws away every edit to an installed playlist. A playlist made in the editor has no file to go back to, so there the button says **Delete**.

## Sharing a playlist

**Export** shows a playlist as Lua. Select the text, copy it into a `.lua` file in a `Playlists` folder, and it works like [one written by hand](@/s3maphore/docs/getting-started/first-playlist.md). A playlist that still uses its own Lua code cannot be exported.

## Without a mouse

The keys on the H3UI settings page move through the window: `W`, `A`, `S`, `D` to move, `Enter` to choose and `Backspace` to go back, unless you changed them. `Escape` also goes back one step at a time. Typing in a field still needs a click in it.
