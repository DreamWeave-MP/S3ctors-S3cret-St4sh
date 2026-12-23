---@module 'doc.s3maphoreTypes'
---@omw-context player

---How much of what buildings, caves and scenery around the player are made of is of some records.

local PlaylistState = require 'scripts.s3.music.playlistState'
local Records = require 'scripts.s3.music.nearby.records'

local pairs, setmetatable = pairs, setmetatable

local Pieces = {}

---By the table a condition asks with.
---@type table<table, { counts: table<string, integer>, share: number }>
local answers = setmetatable({}, { __mode = 'k' })

---@param objects IDPresenceMap
---@param counts table<string, integer>
---@return number
local function shareOf(objects, counts)
  local all, some = PlaylistState.objectsByType.Static or 0, 0
  if all == 0 then return 0 end

  for recordId, count in pairs(counts) do
    if objects[recordId] and Records.isPiece(recordId) then some = some + count end
  end
  return some / all
end

---@param objects IDPresenceMap
---@param share number Of 1.
---@return boolean
function Pieces.make(objects, share)
  local counts, answer = PlaylistState.objectsByRecord, answers[objects]
  if not answer or answer.counts ~= counts then
    answer = { counts = counts, share = shareOf(objects, counts) }
    answers[objects] = answer
  end
  return answer.share > 0 and answer.share >= share
end

return Pieces
