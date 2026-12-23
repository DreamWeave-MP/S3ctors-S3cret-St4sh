+++
title = "Overview"
description = "The mental model behind S3maphore playlists."
weight = 10

[extra]
api_docs = true
kind = "guide"
+++

S3maphore treats music as a collection of contextual playlists. A playlist describes tracks and playback behavior; its `condition` describes when it is eligible; its priority decides what happens when several playlists are eligible at once.

This is the central design reduction: the resolver does not need to understand every reason a playlist might apply. See Cod3x's [S3maphore Playlist Eligibility](@/cod3x/docs/good-designs/s3maphore-playlist-eligibility.md) design study for the problem, the tempting escalation, and the smaller contract that survived.

Much of this needs no playlist file: a [folder](@/s3maphore/index.md#your-own-music), a [music marker](@/s3maphore/docs/getting-started/music-markers.md) or the [playlist window](@/s3maphore/docs/getting-started/playlist-editor.md) makes the playlist for you.

When selection is reevaluated, S3maphore considers eligible playlists in priority order and may stop after finding a valid choice.

## The three pieces

1. **Playlist** — the tracks and playback policy.
2. **Priority** — the ordering used to resolve eligible playlists.
3. **Condition** — when the playlist applies, made with [`When`](@/s3maphore/docs/playlist-authoring/when.md). The playlist window can show and change it.

The built-in rules handle common cases such as cells, regions, combat, weather, and journal values. When your mod needs something more specific, an `isValidCallback` decides with Lua of your own instead. How often it is called is not a timing contract: write it as a cheap query of the current playback state, not as an update loop.
