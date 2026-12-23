---@module 'doc.s3maphoreTypes'
---@omw-context player

---What the game and its mods have for objects, by record ID.

local types = require 'openmw.types'

local StrFind, StrLower, TableConcat = string.find, string.lower, table.concat

local Records = {
  -- Of a part of an ID that more objects have, such as "in_", only this many are looked for.
  MostMatches = 1000,
}

-- What stays where it was put.
local Fixtures = { 'Static', 'Activator', 'Container', 'Door', 'Light' }
local Others = {
  'Apparatus',
  'Armor',
  'Book',
  'Clothing',
  'Creature',
  'Ingredient',
  'LevelledCreature',
  'Lockpick',
  'Miscellaneous',
  'NPC',
  'Potion',
  'Probe',
  'Repair',
  'Weapon',
}

---The ID of every fixture. There are 40000 with Tamriel Rebuilt, so they are not kept for long.
---@type string[]?
local fixtureIds

---@type table<string, S3maphoreRecordMatches>
local matches = {}

---@param kinds string[]
---@param recordId string
---@return any record
---@return string? kind
local function find(kinds, recordId)
  for index = 1, #kinds do
    local kind = types[kinds[index]]
    local record = kind and kind.records[recordId]
    if record then return record, kinds[index] end
  end
end

---@return string[]
local function readFixtureIds()
  local result = {}
  for index = 1, #Fixtures do
    local records = types[Fixtures[index]].records
    for position = 1, #records do
      result[#result + 1] = StrLower(records[position].id)
    end
  end
  return result
end

---@param text string
---@param parts string[]
---@return boolean
local function hasAny(text, parts)
  for index = 1, #parts do
    if StrFind(text, parts[index], 1, true) then return true end
  end
  return false
end

---@param recordId string
---@return boolean
function Records.exists(recordId)
  return find(Fixtures, recordId) ~= nil or find(Others, recordId) ~= nil
end

---Whether objects of a record stay where they were put.
---@param recordId string
---@return boolean
function Records.isFixture(recordId) return find(Fixtures, recordId) ~= nil end

---Whether it is what buildings, caves and scenery are put together from.
---@param recordId string
---@return boolean
function Records.isPiece(recordId) return types.Static.records[recordId] ~= nil end

---What the player knows a fixture as.
---@param recordId string
---@return string?
function Records.nameOf(recordId)
  local record, kind = find(Fixtures, recordId)
  if not record or kind == 'Static' or record.name == '' then return end
  return record.name
end

---The fixtures with any of some texts in their ID, and none of others.
---@param patterns CellMatchPatterns In lower case.
---@return S3maphoreRecordMatches
function Records.matching(patterns)
  local allowed, disallowed = patterns.allowed or {}, patterns.disallowed or {}
  local key = TableConcat({ TableConcat(allowed, '\n'), TableConcat(disallowed, '\n') }, '\n\n')
  local result = matches[key]
  if result then return result end

  fixtureIds = fixtureIds or readFixtureIds()
  local recordIds, count = {}, 0
  for index = 1, #fixtureIds do
    local recordId = fixtureIds[index]
    if hasAny(recordId, allowed) and not hasAny(recordId, disallowed) then
      count = count + 1
      if count <= Records.MostMatches then recordIds[count] = recordId end
    end
  end

  result = { count = count, recordIds = recordIds }
  matches[key] = result
  return result
end

---Let go of what is only needed while conditions are read or edited.
---@return nil
function Records.release() fixtureIds = nil end

return Records
