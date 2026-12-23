---@module 'doc.s3maphoreTypes'
---@omw-context player

local Records = require 'scripts.s3.music.nearby.records'
local camera = require 'openmw.camera'
local gameSelf = require 'openmw.self'
local nearby = require 'openmw.nearby'
local util = require 'openmw.util'

local StrLower = string.lower

local FarthestLook = 8192
local ScreenCenter = util.vector2(0.5, 0.5)

---The record of what the player looks at. Nil for the ground, and for what moves about.
---@return string?
return function()
  local from = camera.getPosition()
  local to = from + camera.viewportToWorldVector(ScreenCenter):normalize() * FarthestLook
  local object = nearby.castRay(from, to, { ignore = gameSelf.object }).hitObject
  local recordId = object and StrLower(object.recordId)
  return recordId and Records.isFixture(recordId) and recordId or nil
end
