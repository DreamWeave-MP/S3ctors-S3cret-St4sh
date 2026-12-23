+++
title = "Music Near Things"
description = "Play music near a silt strider, around Dwemer ruins, in Daedric halls and in a crowd, without placing a marker."
weight = 25

[extra]
api_docs = true
kind = "example"
+++

Every object in the world can start music. This file has a playlist for four of them. All of its conditions can also be made in the [playlist window](@/s3maphore/docs/getting-started/playlist-editor.md), without writing any of this.

```lua
---@type S3maphorePlaylist[]
return {
    -- By the exact object.
    {
        id = 'my-mod/strider',
        priority = PlaylistPriority.CellExact,
        randomize = true,
        condition = When.nearObject({ 'a_siltstrider' }, 1500),
    },
    -- By a part of the ID, for the outside of every Dwemer ruin.
    {
        id = 'my-mod/dwemer-outside',
        priority = PlaylistPriority.Tileset,
        randomize = true,
        condition = When.all {
            When.cellIsExterior(),
            When.nearObjectMatch({ allowed = { 'ex_dwrv' }, disallowed = { 'boulder' } }, 3000),
        },
    },
    -- By what the place is built from.
    {
        id = 'my-mod/daedric-halls',
        priority = PlaylistPriority.Tileset,
        randomize = true,
        condition = When.all {
            When.cellIsExterior(false),
            When.tilesetShare(Tilesets.Daedric, 0.5),
        },
    },
    -- By who is around.
    {
        id = 'my-mod/crowd',
        priority = PlaylistPriority.CellMatch,
        randomize = true,
        condition = When.all {
            When.isInCombat(false),
            When.peopleNearby(5, 1000),
        },
    },
}
```

Each playlist takes its songs from a folder of its own name: `Music/my-mod/strider/`, and so on.

## Without code

1. Go up to the object and look at it.
2. Open the playlist window, and make or pick a playlist.
3. Under **When it plays**, pick **+ Rule**, then **An object is near you**.
4. Pick **Use what I am looking at**. **Choose** lists everything around you instead, by ID and by name.
5. Change the distance if you like, and save.

See [Rules for What Is Nearby](@/s3maphore/docs/api/rules/nearby.md) for what each of them counts.
