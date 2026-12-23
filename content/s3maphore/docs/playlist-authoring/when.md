+++
title = "Say When a Playlist Plays"
description = "Declare a playlist's condition with When, so players can read and change it in the playlist window."
weight = 25

[extra]
api_docs = true
kind = "guide"
+++

A playlist says when it plays with a `condition`, built from the `When` table every playlist file is given:

```lua
return {
    {
        id = 'my-mod/coast',
        priority = PlaylistPriority.Region,
        condition = When.all {
            When.isInCombat(false),
            When.region { 'bitter coast region', 'azura\'s coast region' },
        },
    },
}
```

A condition does what an `isValidCallback` does, and just as fast: S3maphore turns it into a function once, while the playlists load. What it adds is that the [playlist window](@/s3maphore/docs/getting-started/playlist-editor.md) can read it. Players see "The region is Bitter Coast Region or Azura's Coast Region", and can change it without opening your file.

## Putting rules together

| Written as | Matches when |
| --- | --- |
| `When.all { ... }` | Every one of them does. |
| `When.any { ... }` | At least one of them does. |
| `When.isNot(...)` | The one in it does not. |

They go inside each other as deep as you need:

```lua
condition = When.all {
    When.objectExact(Tilesets.Dwemer),
    When.any {
        When.playlistTimeOfDay 'night',
        When.isNot(When.weatherType { 'clear' }),
    },
},
```

## Rules

There is one for each of the [PlaylistRules](@/s3maphore/docs/api/rules/_index.md), with the same name and the same argument. Where a rule takes a table of names that are `true`, a plain list does as well:

```lua
When.combatTargetExact { 'ordinator', 'high ordinator' }
When.combatTargetExact { ['ordinator'] = true, ['high ordinator'] = true }
When.cellNameMatch { allowed = { 'vivec' }, disallowed = { 'sewer' } }
When.timeOfDay(20, 4)
When.musicMarker { 'Balmora' }
When.journal { a1_1_findspymaster = { min = 1, max = 14 } }
When.globalVariable { MyMod_Mood = 3 }
When.fightingVampires()
When.nearObject({ 'a_siltstrider' }, 1500)
When.tilesetShare(Tilesets.Dwemer, 0.5)
When.peopleNearby(5, 1000)
```

Names are compared in lower case, however you write them. A name set to `false` is a mistake: put what must not match in `When.isNot`.

Where a rule takes a `min` and a `max` for each name, either can be left out, and a plain number stands for both.

## States

There is also one for each of these fields of the [PlaylistState](@/s3maphore/docs/api/playlist-state.md):

| Kind | Fields | Written as |
| --- | --- | --- |
| Yes or no | `cellIsExterior`, `cellIsWilderness`, `cellHasWater`, `cellHasHostileActors`, `areaHasHostileActors`, `atMarkerCenter`, `nearWorldMusic`, `isInCombat`, `isExploring`, `isTalking` | `When.isInCombat()`, `When.isInCombat(false)` |
| A number | `normalizedHealth`, `normalizedMagicka`, `normalizedFatigue`, `objectCount`, `cellWaterLevel` | `When.normalizedHealth('<', 0.5)` |
| One of a few | `playlistTimeOfDay`, `movementMode`, `selectedSpellSchool` | `When.movementMode 'sneaking'` |

The comparisons are `==`, `~=`, `<`, `<=`, `>` and `>=`.

## When a condition is not enough

A playlist that has to ask something else, such as another mod's interface, can have an [`isValidCallback`](@/s3maphore/docs/playlist-authoring/rules-and-callbacks.md) instead. A playlist has one or the other, not both. The playlist window shows a callback as a single rule, *This playlist's own check*. Players can add rules around it, but cannot see into it.
