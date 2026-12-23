+++
title = "Conversation Rules"
description = "Rules for whoever the player is talking to."
weight = 50

[extra]
api_docs = true
kind = "PlaylistRules"
+++

These match while a conversation is open, whatever other window is on top of it, and never otherwise. Playlists are picked again when one opens, when someone else takes it over, and when it closes, even though the game is paused.

To replace the song that is playing at once, a playlist needs `interruptMode = INTERRUPT.Override`. `PlaylistPriority.Theme` puts it ahead of the music of any place. See [Character Themes](@/s3maphore/docs/getting-started/themes.md).

All of them take a table of IDs that are `true`. In a [`condition`](@/s3maphore/docs/playlist-authoring/when.md), a plain list does as well.

## `talkingTo`

{{ api_signature(value="Playback.rules.talkingTo(people) -> boolean") }}

Returns `true` while the player talks to any of these, by the record ID of an NPC or a creature.

```lua
condition = When.talkingTo { 'caius cosades', 'vivec_god' }
```

## `talkingToFaction`

{{ api_signature(value="Playback.rules.talkingToFaction(factions) -> boolean") }}

Returns `true` while the player talks to a member of any of these factions. Creatures have none.

```lua
condition = When.talkingToFaction { 'temple' }
```

## `talkingToClass`

{{ api_signature(value="Playback.rules.talkingToClass(classes) -> boolean") }}

Returns `true` while the player talks to someone of any of these classes.

```lua
condition = When.talkingToClass { 'guard', 'ordinator' }
```

## `talkingToRace`

{{ api_signature(value="Playback.rules.talkingToRace(races) -> boolean") }}

Returns `true` while the player talks to someone of any of these races.

```lua
condition = When.talkingToRace { 'dark elf' }
```

## A name nobody has

Once the game has started, S3maphore names every playlist that has music and whose rules ask for a person, faction, class or race that is not in the game.
