---@module 'doc.s3maphoreTypes'
---@omw-context player

---Where the objects are that playlists ask about by the place they stand at, in every cell that is
---looked through. Only the objects of a watched record have one.

local StrLower, next = string.lower, next

local Placements = {}

---@type table<string, true>
local watched = {}
local watchesChanged = false

---@type table<string, S3maphorePlacement[]>
local byRecord = {}
local revision = 0

---@type S3maphorePlacement[]
local None = {}

---Look for the objects of a record. They are known once the cells were looked through again.
---@param recordId string
---@return nil
function Placements.watch(recordId)
  recordId = StrLower(recordId)
  if watched[recordId] then return end
  watched[recordId], watchesChanged = true, true
end

---Whether something is watched that the cells were not looked through for.
---@return boolean
function Placements.isStale() return watchesChanged end

---Every watched record, for the next time cells are looked through. Nil when they are as before.
---@return string[]?
function Placements.takeRequest()
  if not watchesChanged then return end
  watchesChanged = false

  local recordIds = {}
  for recordId in next, watched do
    recordIds[#recordIds + 1] = recordId
  end
  return recordIds
end

---@param placements S3maphorePlacement[]
---@return nil
function Placements.set(placements)
  byRecord, revision = {}, revision + 1
  for index = 1, #placements do
    local placement = placements[index]
    local ofRecord = byRecord[placement.recordId]
    if not ofRecord then
      ofRecord = {}
      byRecord[placement.recordId] = ofRecord
    end
    ofRecord[#ofRecord + 1] = {
      id = placement.id,
      recordId = placement.recordId,
      scale = placement.scale,
      x = placement.x,
      y = placement.y,
      z = placement.z,
    }
  end
end

---For reading only.
---@param recordId string In lower case.
---@return S3maphorePlacement[]
function Placements.of(recordId) return byRecord[recordId] or None end

---A number that is another one after the cells were looked through.
---@return integer
function Placements.revision() return revision end

return Placements
