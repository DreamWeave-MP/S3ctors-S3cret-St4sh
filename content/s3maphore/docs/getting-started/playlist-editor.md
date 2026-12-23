+++
title = "The Playlist Editor"
description = "Change playlists, or make your own, without leaving the game."
weight = 15

[extra]
api_docs = true
kind = "guide"
+++

Press `F6` in game to open the playlist editor, and again to close it. You can pick another key, or a controller button, under [Settings](#settings).

The buttons at the top left switch between your playlists, [the place you are in](@/s3maphore/docs/getting-started/music-here.md), the [add-ons](#add-ons) and the [settings](#settings). The bar across the bottom is the [music player](#the-music-player).

The left side lists the playlists that have music to play. The buttons above the list switch between exploration, battle and event playlists, and the box below them searches by name. Playlists whose music is not installed are left out; **Show hidden** at the bottom lists them. A bright name is a playlist you changed, a dark one is disabled, and a red one has no music. Playlists of an add-on that is off are left out too, and can be opened from the [Add-ons](#add-ons) page. [Stingers](@/s3maphore/docs/getting-started/stingers.md) have a list of their own once there are any. Another list, *Missing*, appears when there are edits to playlists whose files are no longer installed. S3maphore keeps them, and they apply again when the file is back.

Pick a playlist to see it on the right. Under its name is whether it is playing, and why not if it isn't. If another playlist is playing instead, that line names it. Nothing changes until you press **Save**, and leaving unsaved work asks what to do with it.

## The music player

The bar shows the song that is playing, who made it, and the playlist it is from. When it is quiet, it counts down to the next song.

| Button | What it does |
| --- | --- |
| Go to playlist | Opens the playlist that is playing, where you can see why it plays and change it. |
| Previous | Goes back to the song before. |
| Next | Goes on to another song. |
| Music | Switches all music on or off. |

**Listen** at the top of a playlist plays it right away, wherever you are, and **Listen** on the [Songs](#songs) page starts with the song you picked. To hear any other music file, press **Add songs** and then **Listen** above the list of files.

Listening changes nothing in your game. It ends when you press **Stop**, close the window or go somewhere else, and the music that belongs there comes back.

With the window closed, `F7` goes back a song and `F8` skips one. Both keys can be changed under [Settings](#settings).

## Making a playlist

**New playlist** asks for a name, a description you can leave empty, when it plays, and where, or against whom. It offers the place and region you are standing in. **Create** then lists the files in your `Music` folders, those without a name of their own first: pick the ones you want, press **Done**, and **Save**.

A new playlist plays instead of the ones that came with S3maphore wherever it matches. If nothing limits where it plays, saving it asks whether you meant that.

## On and off

The **Enabled** button under a playlist's name switches it off, and then says **Disabled**. A disabled playlist never plays by itself, but you can still listen to it.

## When it plays

A playlist plays when its rules are true. Each rule has a frame, and a group's frame goes around everything in the group. Click a rule to open it, change its values, turn it into its opposite, replace it or remove it.

**+ Rule** adds one from a list, sorted by the question it answers: where you are, when it is, who you are fighting or [talking to](@/s3maphore/docs/getting-started/themes.md), and how you are doing. **Choose** lists what the game knows, such as its regions, quests and factions, and **Use where I am now** fills in the place you are standing in. For a rule about an object near you, **Use what I am looking at** fills in what is in the middle of the screen.

**+ Group** adds a set of rules of its own, so you can say "in a Dwemer ruin, and either at night or while fighting". Click a group to choose whether it needs all of its rules or just one.

*This playlist's own check* stands for code in the playlist's file, which cannot be shown here. You can add rules around it, or remove it. **Reset rules** undoes changes to the rules alone.

## Songs

Pick a song, and the buttons above the list are for that one:

| Button | What it does |
| --- | --- |
| Listen | Plays it now, or stops it. Picking the song a second time plays it too. |
| Copy to | Adds it to another playlist: press it, then click that playlist on the left. That playlist is saved at once. |
| Up, Down | Changes the order, which matters when the playlist does not shuffle. |
| Details | What the song is called, who made it, and its album and year. |
| Remove | Takes it out of the playlist. |

**Add songs** lists the files in your `Music` folders, and the box above them searches by name, artist, album and file. Pick a file to add it, and pick it again to take it out. A song that says *Missing* is not installed.

What you write under **Details** belongs to the song, so it shows in every playlist the song is in. **Reset** brings back what it came with.

## Options

| Option | What it does |
| --- | --- |
| Importance | What kind of playlist this is, such as *Region* or *City*. When several playlists match, the one with the lowest number plays. An installed playlist can only use the kinds of its own list: see [priority](@/s3maphore/docs/playlist-authoring/priority.md). |
| Fine-tuning | Shows the number, and moves the playlist ahead of others of the same kind (`-1`, `-10`) or behind them (`+1`, `+10`). |
| When another could play | Whether other music can cut its song short. Rest the pointer on the value to read what it does. |
| Fade out | How many seconds a song takes to fade when it is cut short. Empty uses the setting. |
| Shuffle | Plays the songs in a random order. |
| Repeat | Starts over after the last song. |
| Play one song only | Plays a single song, and then nothing until you load a saved game. |
| Stay silent | Plays nothing while this playlist is the one that would play, and keeps other music quiet too. |
| Silence between songs | How long it stays quiet after a song: as in the settings, not at all, or for a time you set here. *How often* is the chance of that silence; otherwise the settings decide. |
| Borrow songs from | Other playlists whose songs this one plays now and then. *How often* is the chance of a borrowed song. |

## About

The playlist's name, its description, and who made its music. The name is what the list, the player and the message at the start of a song show.

## Add-ons

**Add-ons** lists the sets of playlists that are installed. Each says what it plays, which mod its music comes from, how many of its songs were found, and whether another set plays in the same places. The links can be selected and copied. Click one of its playlists to open it; the **Add-on** button on a playlist leads back. Its switch turns all of its playlists on or off at once, and is part of your saved game.

If S3maphore could not use a playlist file, **Problems** is at the top of that list. It names the file and says what is wrong with it. Everything else still plays. [Music markers](@/s3maphore/docs/getting-started/music-markers.md) with a mistake are listed there too.

## Settings

**Settings** holds what goes for all music. Pick a group on the left. A change counts at once, and is kept for every character. What the pointer is on, or the control you moved to, is explained at the bottom. A number can be typed, or changed with **-** and **+**. **Reset** puts the open group back to how it came.

To change a key, click it under **Keys** and press the new one; `Escape` leaves it as it was. **X** takes a key away. The key that opens the window can only be taken away while a controller button does the same.

## Where edits are kept

Edits, names and credits, new playlists and the on/off switch are part of your saved game. Save the game to keep them. Another character's saves are not affected, and playlist files are never changed.

**Restore original** throws away every edit to an installed playlist. A playlist made in the window has no file to go back to, so there the button says **Delete**.

## Sharing a playlist

**Share** shows a playlist as one text, with its names and credits. Click in it, select everything with `Ctrl+A`, and copy it with `Ctrl+C`. Below it are the music files the playlist needs, which have to be given along with it.

**As a songbook** shows it as the text of a book instead, which puts the playlist inside a mod: see [songbooks](@/s3maphore/docs/getting-started/songbooks.md).

To use one that somebody gave you, press **New playlist** and then **Paste a shared one**. Click in the box, paste with `Ctrl+V`, and press **Open**. Look it over, and press **Save** to keep it. Changes to a playlist you have installed too are made to that one. Any other is a new playlist, and gets a number if you already have one of that name.

The same text also works as a file that ends in `.lua`, in a `Playlists` folder. A playlist with a check of its own in code cannot be shared this way; give them its file instead.

## Another language

What the window says is in `l10n/S3maphorePlaylists/en.yaml`. Copy that file to one named after your language, such as `de.yaml`, and translate what is between the quotes. Anything you leave out stays in English. Swedish has the settings so far.

## Without a mouse

The keys on the H3UI settings page move through the window: `W`, `A`, `S`, `D` to move, `Enter` to choose and `Backspace` to go back, unless you changed them. `Escape` also goes back one step at a time. Typing in a field still needs a click in it.

`Space`, or `X` on a controller, listens to the song that is picked on the Songs page, and to the open playlist everywhere else. `Delete`, or `Y` on a controller, removes the picked song. Both are on the H3UI settings page as *Use* and *Remove*.

On a controller, the left and right shoulder buttons go to the previous and next song while the window is open.
