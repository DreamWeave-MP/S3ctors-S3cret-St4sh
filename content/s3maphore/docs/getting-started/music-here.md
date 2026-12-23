+++
title = "Music Where You Stand"
description = "Give any place its own music while you are in it, without leaving the game."
weight = 11

[extra]
api_docs = true
kind = "guide"
+++

You can score the world while you walk through it. You need no files and no OpenMW-CS.

1. Go to the place, and press `F6`.
2. Press **Here** at the top left.
3. Click the music on the left. It plays at once, and every time you come back.

The list has every playlist you have the music for. Below those, with a slash at the end, are the folders in `Music` that no playlist uses. To use songs of your own, put them in a folder there and restart the game.

Save your game to keep what you did.

## Where it plays

**Where** says what the music is for:

| Where | What it means |
| --- | --- |
| Around this spot | A circle around you, as wide as **Reach** says. |
| Only in ... | The house, cave or other place you are in. |
| Anywhere in ... | The town, with its houses. |
| Near the music marker ... | A place that a mod gave music to. Yours plays there instead. |
| In the region ... | The whole region. |

A smaller place comes before a larger one it is in, and your spots come before everything except music for battles and conversations. In two of your spots at once, the smaller one plays.

The music of a spot or a marker starts as you walk in and stops as you leave. For a building, a town or a region, the song that plays ends first, unless you switch off **Finish the song first** in the settings.

**Reach** is in game units. A house is about 1000 across, and a map square 8192. While you are in a spot of yours you can change its reach and hear the difference. Under the name of the place it says how far you are from the edge.

## Changing it later

Go back and open **Here**. Clicking other music replaces what plays there. **Name** calls it something else, and **Delete** removes it.

**Edit** opens it as a playlist, with everything the [playlist editor](@/s3maphore/docs/getting-started/playlist-editor.md) can do. To have a spot play one thing at night and another by day, press **Edit** and add the rule *The hour is between...* for the night. Then go back to **Here** and click the music for the rest of the time.

The list below that shows what could play right now, the most important first. If your music is not the one that plays, this is where to see what comes before it. Click one to open it.

## Giving it to others

Press **Edit**, then **Share**. The text holds the spot too, so it plays at the same place for whoever pastes it under **New playlist**, or puts it in a `Playlists` folder. The songs are not in the text. Whoever gets it needs those too.

To put the spot in a plugin, the text also says which [music marker](@/s3maphore/docs/getting-started/music-markers.md) to clone in OpenMW-CS, at what scale and where.

## In a playlist file

A playlist brings its spots along in `spots`. Any playlist can ask for one by its `id`, in lower case, as for a music marker:

```lua
return {
  {
    id = 'Behind the Counter',
    priority = 238,
    tracks = { 'music/tavern/one.mp3' },
    condition = When.musicMarker { 'the counter' },
    spots = {
      {
        id = 'the counter',
        name = 'The Counter',
        radius = 512,
        space = "seyda neen, arrille's tradehouse",
        x = -520,
        y = -220,
        z = 390,
      },
    },
  },
}
```

`space` is the ID of the cell, or `sys::default` for the world outside. `radius` is 8192 at most.
