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

---The texts that say anything, in lower case. An empty one is in every ID.
---@param parts? string[]
---@return string[]
local function filled(parts)
  local result = {}
  for index = 1, parts and #parts or 0 do
    if StrFind(parts[index], '%S') then result[#result + 1] = StrLower(parts[index]) end
  end
  return result
end

---@param text string
---@param parts string[]
---@param found? table<string, true> Takes note of every part that is in it.
---@return boolean
local function hasAny(text, parts, found)
  local result = false
  for index = 1, #parts do
    local part = parts[index]
    if StrFind(text, part, 1, true) then
      if not found then return true end
      found[part], result = true, true
    end
  end
  return result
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
---@param patterns CellMatchPatterns
---@return S3maphoreRecordMatches
function Records.matching(patterns)
  local allowed, disallowed = filled(patterns.allowed), filled(patterns.disallowed)
  local key = TableConcat({ TableConcat(allowed, '\n'), TableConcat(disallowed, '\n') }, '\n\n')
  local result = matches[key]
  if result then return result end

  fixtureIds = fixtureIds or readFixtureIds()
  ---@type table<string, true>
  local found = {}
  local recordIds, count = {}, 0
  for index = 1, #fixtureIds do
    local recordId = fixtureIds[index]
    if hasAny(recordId, allowed, found) and not hasAny(recordId, disallowed) then
      count = count + 1
      if count <= Records.MostMatches then recordIds[count] = recordId end
    end
  end

  local missing = {}
  for index = 1, #allowed do
    if not found[allowed[index]] then missing[#missing + 1] = allowed[index] end
  end

  result = { asked = #allowed, count = count, missing = missing, recordIds = recordIds }
  matches[key] = result
  return result
end

---Let go of what is only needed while conditions are read or edited.
---@return nil
function Records.release() fixtureIds = nil end

return Records
