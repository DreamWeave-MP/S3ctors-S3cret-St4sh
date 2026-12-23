---@module 'doc.s3maphoreTypes'
---@omw-context player

---Has playlists picked again when the player comes near something a rule asks about, or leaves it.

local Objects = require 'scripts.s3.music.nearby.objects'
local People = require 'scripts.s3.music.nearby.people'
local Records = require 'scripts.s3.music.nearby.records'
---@type StateChangedFlags
local StateChangedFlags = require 'scripts.s3.music.enum.stateChangedFlags'

local LookPeriod = 0.1

local sinceLook = 0

---@type S3maphoreStateWatcher
return {
  update = function(dt)
    sinceLook = sinceLook + dt
    if sinceLook < LookPeriod then return end
    sinceLook = 0

    Records.release()
    local objectsChanged, peopleChanged = Objects.update(), People.update()
    if objectsChanged or peopleChanged then return StateChangedFlags.NEARBY end
  end,
}
