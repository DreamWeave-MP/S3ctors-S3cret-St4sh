+++
title = "Journal and Services Rules"
description = "Rules for quest journal stages and nearby merchant services."
weight = 40

[extra]
api_docs = true
kind = "PlaylistRules"
+++

## `journal`

{{ api_signature(value="Playback.rules.journal(journalDataMap) -> boolean") }}

Returns `true` when any named quest has a journal stage inside its inclusive `min`/`max` range. A missing bound is unbounded.

```lua
local InformantStages = {
    A1_V_VivecInformants = { min = 50, max = 55 },
}

isValidCallback = function()
    return Playback.rules.journal(InformantStages)
end
```

Quest IDs are the engine quest identifiers. Keep the table outside the callback so the journal cache can reuse it.

## `globalVariable`

{{ api_signature(value="Playback.rules.globalVariable(variableRanges) -> boolean") }}

Returns `true` when any one of the named MWScript global variables is inside its inclusive `min`/`max` range. A missing bound is unbounded, and a plain number is the only value that matches.

```lua
condition = When.globalVariable { MyMod_Mood = 3 }
condition = When.globalVariable { MyMod_Danger = { min = 50 } }
```

Names may be written in upper or lower case. For several variables that all have to match, put one `When.globalVariable` for each in `When.all`.

S3maphore looks at the variables that playlists ask about twice a second, also while a dialogue is open, and at none if no playlist does. A variable has no value until it was looked at for the first time, just after loading. One that no installed mod has never matches, and is listed among the problems in the playlist window with the playlist that asks for it.

[Let Your Quest Set the Mood](@/s3maphore/docs/examples/quest-mood.md) shows the whole of it.

## `killCount`

{{ api_signature(value="Playback.rules.killCount(countRanges) -> boolean") }}

Returns `true` when as many of any one of the named creatures or people have died as its inclusive `min`/`max` range says. With no range one is enough, and a plain number is the only count that matches.

```lua
condition = When.killCount { dagoth_ur_1 = {} }
condition = When.killCount { ['cliff racer'] = { min = 50 } }
condition = When.killCount { TotalKills = { min = 100 } }
```

Names are record IDs, in upper or lower case. `TotalKills` counts every death. The [kill counts](@/s3maphore/docs/api/playlist-state.md#kill-counts) do not say who did it.

## `localMerchantType`

{{ api_signature(value="Playback.rules.localMerchantType(services) -> boolean") }}

Returns `true` when a nearby actor offers every requested service with the requested boolean value. It does not match while the player is in combat.

Supported service keys include `Apparatus`, `Armor`, `Barter`, `Books`, `Clothing`, `Enchanting`, `Ingredients`, `Lights`, `Misc`, `MagicItems`, `Repair`, `RepairItem`, `Spellmaking`, `Spells`, `Training`, `Travel`, `Picks`, `Potions`, `Probes`, and `Weapon`.

```lua
local Armorer = {
    Armor = true,
    Repair = true,
}

isValidCallback = function()
    return Playback.rules.localMerchantType(Armorer)
end
```

The rule succeeds on the first nearby actor satisfying all entries. In a cell with several merchants, combine it with `cellNameExact` or `cellNameMatch` to avoid an overly broad match.
