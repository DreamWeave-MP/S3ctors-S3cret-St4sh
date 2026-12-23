+++
title = "Rules for What Is Nearby"
description = "Rules for objects and people within a distance, and for what a place is built from."
weight = 35

[extra]
api_docs = true
kind = "PlaylistRules"
+++

These rules turn anything that already stands in the world into a music marker. Nothing has to be placed, and it works for the objects of mods that never heard of S3maphore. All of them are in the [playlist window](@/s3maphore/docs/getting-started/playlist-editor.md) under **Where**.

Distances are in the units of the game: a person is about 130 units tall, and a map square is 8192 units wide. Height counts too.

Music does not flicker at the edge. Once something is near, it stays near until you are a tenth farther away than the distance you asked for.

## `nearObject`

{{ api_signature(value="Playback.rules.nearObject(objects, distance) -> boolean") }}

Returns `true` while the player is within `distance` units of any of the objects, given by record ID or as one of the [Tilesets](@/s3maphore/docs/api/playlist-environment.md).

```lua
condition = When.nearObject({ 'a_siltstrider' }, 2000),
```

```lua
condition = When.nearObject(Tilesets.Daedric, 3000),
```

`distance` is a number from 1 to 8192. Outdoors S3maphore knows the objects of the map squares around yours, so 8192 is as far as it can be sure of. `ScanAdjacentExteriorCells` makes no difference here.

This is for things that stay put. An object is where it was when you came into its cell: a creature that walks off, or a barrel that is moved by a script, takes no music along. An object that is disabled when you arrive does not count.

## `nearObjectMatch`

{{ api_signature(value="Playback.rules.nearObjectMatch(patterns, distance) -> boolean") }}

The same, for every static, activator, container, door and light with a text in its record ID. `disallowed` is optional.

```lua
condition = When.nearObjectMatch({ allowed = { 'ex_dwrv' }, disallowed = { 'boulder' } }, 2500),
```

The texts are looked up once, while playlists load, and cost nothing while you play.

At most 1,000 kinds of object count for one rule. In the unmodded game `ex_dwrv` has 41, `shrine` 46, and `in_` over 2,000. A rule that finds more is listed under **Problems**, and uses the first 1,000.

## `tilesetShare`

{{ api_signature(value="Playback.rules.tilesetShare(objects, share) -> boolean") }}

Returns `true` when at least a `share` of the statics here are some of these: `0.5` is half of them. [`objectExact`](@/s3maphore/docs/api/rules/presence.md) with a tileset is content with a single piece, so one Dwemer pipe in a mine is enough for it. This one asks what the place is mostly made of.

```lua
condition = When.tilesetShare(Tilesets.Dwemer, 0.5),
```

It counts the statics of the cell you are in, and outdoors those of the squares around it as well unless `ScanAdjacentExteriorCells` is off. Doors, lights and containers do not count.

Furniture, rubble and loose rocks are statics too, so few places are all one thing. In the unmodded game, half is right for ruins and too much for caves:

| Interiors with any piece of | Reach half | Reach a fifth |
| --- | --- | --- |
| `Tilesets.Daedric` | 52 of 62 | 56 of 62 |
| `Tilesets.Dwemer` | 34 of 55 | 53 of 55 |
| `Tilesets.Cave` | 27 of 270 | 134 of 270 |

Outdoors there is so much ground and so many trees that no share fits. Use `nearObject` or `nearObjectMatch` for a ruin you can walk up to.

## `peopleNearby`

{{ api_signature(value="Playback.rules.peopleNearby(people, distance) -> boolean") }}

Returns `true` while at least so many living NPCs are within `distance` units. The player does not count, and neither do creatures. They are counted once a second, where they are at that moment.

```lua
condition = When.peopleNearby(5, 1000),
```

Half of the interiors of the unmodded game that have anybody in them have one person. Five within 1000 units is busier than seven in eight of them. For a place where nobody is around, turn it around: `When.isNot(When.peopleNearby(1, 2000))`.

## Mistakes

A record ID that no installed mod has, a text that is in no ID, or a tileset nobody installed is listed under **Problems** in the playlist window, with the file it is in. The playlist is still used, for whatever else its rule asks for. A distance, share or number that makes no sense keeps the playlist from being used, and is listed as well.

While you edit a playlist in the window, the same is said beside the list.

## In a callback

An `isValidCallback` can ask these rules too. Keep the tables outside of it, as for any other rule: a new table each time is a new question each time. Objects that only a callback asks for are not looked for until it first runs, so the answer is `false` until your cell was looked through again.

When an answer changes, playlists are picked again, and [`S3maphoreStateChanged`](@/s3maphore/docs/api/events.md) carries the `NEARBY` flag.
