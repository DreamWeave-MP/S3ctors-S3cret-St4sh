+++
title = "PlaylistState"
description = "The contextual state available to every playlist callback."
weight = 30

[extra]
api_docs = true
kind = "state"
+++

`PlaylistState` is the read-only context behind `Playback.state` and `I.S3maphore.state`. It describes the player's location, nearby content, combat, player condition, and the current playback inputs. `Playback` is provided by the [PlaylistEnvironment](@/s3maphore/docs/api/playlist-environment.md).

The [event-driven resolution genealogy](@/cod3x/docs/good-designs/s3maphore-event-resolution.md) shows how these state fields became explicit invalidation inputs rather than facts the resolver blindly polled every update.

Inside a playlist callback:

```lua
isValidCallback = function()
    return Playback.state.cellIsExterior
        and Playback.state.weather == 'rain'
        and not Playback.state.isInCombat
end
```

`I.S3maphore.getState()` returns a read-only snapshot. `I.S3maphore.state` is a live read-only proxy. A snapshot is useful when inspecting several values together; the live proxy is the normal choice inside a callback.

## Location

| Field | Type | Meaning |
| --- | --- | --- |
| `cellName` | `string` | Lowercased cell name. For an unnamed cell, this is the lowercased cell ID. |
| `cellId` | `string` | Engine cell identifier. Use it for cache/debug keys; prefer `cellName` for portable playlist rules. |
| `cellIsExterior` | `boolean` | Whether the cell is exterior-like. Cells tagged `QuasiExterior` also return `true`. |
| `cellIsWilderness` | `boolean` | Whether the player is outdoors where the cell has no name of its own, away from towns and camps. |
| `currentGrid` | `{ x: integer, y: integer }?` | The current actual exterior grid coordinate. `nil` indoors and in quasi-exteriors. |
| `nearestRegion` | `string?` | The current region, lowercased by the engine data. For interiors without a region, a teleport door destination may provide it. |
| `weather` | `string?` | Current weather record ID. It may be unavailable during initial setup. |
| `cellHasWater` | `boolean` | Whether the current cell has water. |
| `nearWorldMusic` | `boolean` | Whether an object that [plays music itself](@/s3maphore/docs/getting-started/music-in-the-world.md) is in hearing range. It stays `true` while that object waits for a fight to end. |
| `cellWaterLevel` | `number?` | Water level when the current cell provides one. |
| `playlistTimeOfDay` | `TimeOfDay` | One of `night`, `morning`, `afternoon`, or `evening`. |

`currentGrid` is the actual exterior coordinate, not a 3×3 area. The area used by presence collection is described in [CellPresence](@/s3maphore/docs/api/cell-presence.md).

## Music markers

| Field | Type | Meaning |
| --- | --- | --- |
| `musicPlace` | `string?` | The Name of the [music marker](@/s3maphore/docs/getting-started/music-markers.md) the player is near, in lower case. `nil` when there is none. Markers of the same Name are one place, and only one place is current at a time. |
| `musicPlaceSince` | `number?` | The simulation time, as `core.getSimulationTime()` gives it, at which the player came to `musicPlace`. It starts over when a save is loaded. |
| `atMarkerCenter` | `boolean` | Whether the player is in the inner half of a marker of `musicPlace`. |

They are updated a few times a second while the game is not paused, and `S3maphoreStateChanged` is sent with the `PLACE` flag when `musicPlace` or `atMarkerCenter` changed. They keep what they said while the player goes through a door, until the cell behind it was looked through.

## Presence

| Field | Type | Meaning |
| --- | --- | --- |
| `objectsByRecord` | `table<string, integer>` | Record ID to instance count in the current cell or exterior 3×3 grid, according to `ScanAdjacentExteriorCells`. |
| `objectsByType` | `table<string, integer>` | OpenMW type name to instance count, such as `Static`, `Container`, `NPC`, or `Creature`, in the selected presence scope. |
| `objectsByContentFile` | `table<string, integer>` | Content file to object count in the selected presence scope. |
| `staticObjectContentFiles` | `string[]` | Content files that contributed static objects in the selected presence scope. |
| `objectCount` | `number` | Total object count in the selected scope, computed from `objectsByType`. |

Counts are counts of instances, not merely presence flags. A lookup such as `state.objectsByRecord['some_id']` returns the number of instances, or `nil` when the record is absent. The built-in [presence rules](@/s3maphore/docs/api/rules/presence.md) apply the common checks for you.

For actual exterior cells, the default `ScanAdjacentExteriorCells = true` uses the scanned 3×3 area. Set it to `false` to let object-based playlist rules use only the player's current exterior cell. The collector continues maintaining the 3×3 data so changing the setting takes effect immediately without a rescan. Interior and quasi-exterior object scope remains the current cell.

## Hostility and combat

| Field | Type | Meaning |
| --- | --- | --- |
| `cellHasHostileActors` | `boolean` | A living actor in the player's current cell has a sufficiently high fight value. |
| `areaHasHostileActors` | `boolean` | A living hostile actor exists anywhere in the current exterior 3×3 grid. Indoors this reflects the current cell. |
| `combatTargets` | `openmw.LObject[]` | Current combat targets in insertion order. |
| `isInCombat` | `boolean` | Music-adjusted combat state. It reflects the `BattleEnabled` setting. |
| `isExploring` | `boolean` | Music-adjusted exploration state. It is distinct from `not isInCombat` because settings can disable exploration music. |

`I.S3maphore.isInCombat()` is the raw combat query and does not apply the music setting. `state.isInCombat` is the value intended for playlist selection.

## Conversation

| Field | Type | Meaning |
| --- | --- | --- |
| `isTalking` | `boolean` | A conversation is open, though another window, such as barter, may be on top of it. |
| `speaker` | `S3maphoreSpeaker?` | Who it is with, or `nil` when none is open. |

`speaker` has these, all in lower case:

| Field | Type | Meaning |
| --- | --- | --- |
| `recordId` | `string` | The record ID of the NPC or creature. |
| `class` | `string?` | The ID of their class. Creatures have none. |
| `race` | `string?` | The ID of their race. Creatures have none. |
| `factions` | `table<string, true>` | The IDs of the factions they are in. |

The [conversation rules](@/s3maphore/docs/api/rules/conversation.md) read these for you.

## Player state

| Field | Type | Meaning |
| --- | --- | --- |
| `normalizedHealth` | `number` | Current health divided by base health, rounded to two decimals. |
| `normalizedMagicka` | `number` | Current magicka divided by base magicka, rounded to two decimals. |
| `normalizedFatigue` | `number` | Current fatigue divided by base fatigue, rounded to two decimals. |
| `movementMode` | `string` | `standing`, `walking`, `running`, `sneaking`, `swimming`, or `flying`. |
| `selectedSpellSchool` | `string?` | The selected spell's school, such as `destruction`, or `nil` when no spell is selected. |

These normalized values describe the player. [The `dynamicStatThreshold` rule](@/s3maphore/docs/api/rules/combat.md#dynamicstatthreshold) describes combat-target percentages instead.

## Persistence

| Field | Type | Meaning |
| --- | --- | --- |
| `killCounts` | `table<string, number>` | Global counts of actors that have died during the playthrough. `TotalKills` is the aggregate. This does not prove that the player caused the death. |

### Kill counts

S3maphore builds `killCounts` from observed actor-death events rather than a hardcoded list of creatures or NPCs. Each actor record ID is a key whose value is the number of observed deaths for that record. `TotalKills` contains the aggregate count across all record IDs.

The map is part of the global script's save data and is restored when the save is loaded. Treat it as read-only. A missing record ID means no death has been recorded for it yet; use `or 0` when comparing counts:

```lua
local function hasRecordedDeath(recordId, minimum)
    return (Playback.state.killCounts[recordId] or 0) >= minimum
end

isValidCallback = function()
    return hasRecordedDeath('dagoth_ur', 1)
end
```

[`When.killCount`](@/s3maphore/docs/api/rules/quest-and-services.md#killcount) does the same without code.

These are world/death observations, not a player-kill ledger. Counts may include actors killed by other actors, scripted effects, or other causes that produce the same death event.

## Global variables

| Field | Type | Meaning |
| --- | --- | --- |
| `globalVariables` | `table<string, number>` | What the global variables of MWScript are, by name. |

Only the variables somebody asks for are read. Asking for one starts that, so it is `nil` the first time and has its value a moment later, when playlists are picked again. It stays `nil` when there is no such variable. Names may be written in upper or lower case.

```lua
isValidCallback = function()
    local mood = Playback.state.globalVariables.MyMod_Mood
    return mood ~= nil and mood >= 3
end
```

[`When.globalVariable`](@/s3maphore/docs/api/rules/quest-and-services.md#globalvariable) does the same without code. A copy from `getState()` holds what was known when it was made, and asks for nothing.

State tables are read-only at the top level. Treat nested maps and arrays as engine-owned data: read them, do not mutate them or retain assumptions about their identity between updates.

## Example: combine state and rules

```lua
local ExploreCells = {
    ['bitter coast'] = true,
    ['ashlands'] = true,
}

local Weather = {
    rain = true,
    thunder = true,
}

return {
    {
        id = 'my-mod/storm-explore',
        priority = PlaylistPriority.Explore,
        randomize = true,
        isValidCallback = function()
            local state = Playback.state
            return state.isExploring
                and state.cellIsExterior
                and Playback.rules.region(ExploreCells)
                and Playback.rules.weatherType(Weather)
        end,
    },
}
```
