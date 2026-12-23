+++
title = "Playlist"
description = "The data structure registered with S3maphore."
weight = 10

[extra]
api_docs = true
kind = "api"
+++

## `S3maphorePlaylist`

{{ api_signature(value="S3maphorePlaylist -> table") }}

A playlist is a table containing an `id`, a `priority`, and either a `condition` or an `isValidCallback`. A playlist file returns an array of these tables. See the complete [Playlist Specification](@/s3maphore/docs/playlist-authoring/specification.md) for every supported field.

Cod3x's [S3maphore Playlist Eligibility Design Study](@/cod3x/docs/good-designs/s3maphore-playlist-eligibility.md) explains why the callback is the small policy boundary behind the resolver.

### Required fields

`id` is the playlist's stable identifier. It is also used as a folder name when `tracks` is not provided.

`priority` is the playlist's place in resolution. Use the exported `PlaylistPriority` values instead of scattering magic numbers through a music pack.

### When it plays

A `condition`, [declared with `When`](@/s3maphore/docs/playlist-authoring/when.md), says when the playlist applies in a form the playlist window can show and change.

An `isValidCallback` is a function that decides instead, and returns `true` when the playlist applies. Playlist files use the `Playback` binding from the [PlaylistEnvironment](@/s3maphore/docs/api/playlist-environment.md); programmatically registered playlists can use the callback argument. The callback should not mutate game state or act as a timer. See [Playback](@/s3maphore/docs/api/playback.md) for its state and rules.
