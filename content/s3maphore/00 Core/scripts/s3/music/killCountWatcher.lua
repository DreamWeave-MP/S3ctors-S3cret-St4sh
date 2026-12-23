---@module 'doc.s3maphoreTypes'
---@omw-context player

---Has playlists picked again when something died, once one of them asks about that.

local MusicManager = require 'scripts.s3.music.musicManager'
local PlaylistState = require 'scripts.s3.music.playlistState'

local KillCountWatcher = {}

local asked = false
---@type table<string, number>?
local seen

---@return nil
function KillCountWatcher.watch() asked = true end

---@return S3maphoreStateChangedFlag?
function KillCountWatcher.update()
  -- The counts are another table after every death.
  if not asked or PlaylistState.killCounts == seen then return end
  seen = PlaylistState.killCounts
  return MusicManager.STATE_FLAGS.KILLS
end

return KillCountWatcher
