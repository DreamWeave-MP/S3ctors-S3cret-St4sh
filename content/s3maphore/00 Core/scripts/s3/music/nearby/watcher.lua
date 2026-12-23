---@module 'doc.s3maphoreTypes'
---@omw-context player

---Has playlists picked again when the player comes near something a rule asks about, or leaves it.

local Objects = require 'scripts.s3.music.nearby.objects'
local People = require 'scripts.s3.music.nearby.people'
local Records = require 'scripts.s3.music.nearby.records'
---@type StateChangedFlags
local StateChangedFlags = require 'scripts.s3.music.enum.stateChangedFlags'
local core = require 'openmw.core'

local GetRealTime = core.getRealTime

local LookPeriod = 0.1

local nextLook = 0

---@type S3maphoreStateWatcher
return {
  -- By the clock, as nothing is watched during silence, and the song after it is picked at once.
  update = function()
    local now = GetRealTime()
    if now < nextLook then return end
    nextLook = now + LookPeriod

    Records.release()
    local objectsChanged, peopleChanged = Objects.update(), People.update()
    if objectsChanged or peopleChanged then return StateChangedFlags.NEARBY end
  end,
}
