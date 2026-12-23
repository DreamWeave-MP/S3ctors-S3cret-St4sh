---@module 'doc.s3maphoreTypes'
---@omw-context player

---What is looked at a few times a second while the game runs, for playlists to be picked again when it
---changed. Each has a flag of its own in enum/stateChangedFlags.

---@type S3maphoreStateWatcher[]
return {
  require 'scripts.s3.music.musicPlaces',
  require 'scripts.s3.music.globalVariableWatcher',
  require 'scripts.s3.music.killCountWatcher',
  require 'scripts.s3.music.nearby.watcher',
}
