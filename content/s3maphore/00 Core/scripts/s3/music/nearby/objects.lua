---@module 'doc.s3maphoreTypes'
---@omw-context player

---Whether the player is near an object of some records. Each question is kept with its answer, and
---asked again only once the player went far enough for that to change.

local Placements = require 'scripts.s3.music.placements'
local Records = require 'scripts.s3.music.nearby.records'
local gameSelf = require 'openmw.self'

local MathHuge, MathSqrt, StrFormat, StrLower, TableConcat, TableSort, next, setmetatable =
  math.huge, math.sqrt, string.format, string.lower, table.concat, table.sort, next, setmetatable

-- How much farther than it takes to come near one has to go to leave.
local LeaveFactor = 1.1

local Objects = {}

---By the table a condition asks with, and the distance. Both this and the next forget the questions
---of a condition that is gone.
---@type table<table, table<number, S3maphoreNearQuestion>>
local asked = setmetatable({}, { __mode = 'k' })

---By what is asked, so that conditions which ask the same share one.
---@type table<string, S3maphoreNearQuestion>
local questions = setmetatable({}, { __mode = 'v' })

---@param objects IDPresenceMap
---@return string[]
local function listed(objects)
  local recordIds = {}
  for recordId, wanted in next, objects do
    if wanted then recordIds[#recordIds + 1] = StrLower(recordId) end
  end
  TableSort(recordIds)
  return recordIds
end

---@param patterns CellMatchPatterns
---@return string[]
local function matched(patterns) return Records.matching(patterns).recordIds end

---@param question S3maphoreNearQuestion
---@return nil
local function gather(question)
  local xs, ys, zs, count = question.xs, question.ys, question.zs, 0
  local recordIds = question.recordIds
  for index = 1, #recordIds do
    local placements = Placements.of(recordIds[index])
    for position = 1, #placements do
      local placement = placements[position]
      count = count + 1
      xs[count], ys[count], zs[count] = placement.x, placement.y, placement.z
    end
  end
  question.count, question.revision = count, Placements.revision()
end

---@param question S3maphoreNearQuestion
---@param x number
---@param y number
---@param z number
---@return nil
local function answer(question, x, y, z)
  if question.revision == Placements.revision() then
    local dx, dy, dz = x - question.x, y - question.y, z - question.z
    if dx * dx + dy * dy + dz * dz < question.slack * question.slack then return end
  else
    gather(question)
  end

  local xs, ys, zs, nearest = question.xs, question.ys, question.zs, MathHuge
  for index = 1, question.count do
    local dx, dy, dz = x - xs[index], y - ys[index], z - zs[index]
    local squared = dx * dx + dy * dy + dz * dz
    if squared < nearest then nearest = squared end
  end
  nearest = MathSqrt(nearest)

  local distance = question.distance
  local leave = distance * LeaveFactor
  local isNear = nearest <= (question.isNear and leave or distance)
  question.isNear = isNear
  question.slack = isNear and leave - nearest or nearest - distance
  question.x, question.y, question.z = x, y, z
end

---@param argument table
---@param distance number
---@param recordIdsOf fun(argument: table): string[]
---@return boolean
local function isNear(argument, distance, recordIdsOf)
  local position = gameSelf.position
  local x, y, z = position.x, position.y, position.z

  local byDistance = asked[argument]
  if not byDistance then
    byDistance = {}
    asked[argument] = byDistance
  end

  local question = byDistance[distance]
  if question then
    answer(question, x, y, z)
    return question.isNear
  end

  local recordIds = recordIdsOf(argument)
  local key = StrFormat('%s\n%s', distance, TableConcat(recordIds, '\n'))
  question = questions[key]
  if not question then
    question = {
      count = 0,
      distance = distance,
      isNear = false,
      recordIds = recordIds,
      revision = -1,
      slack = 0,
      told = false,
      x = 0,
      xs = {},
      y = 0,
      ys = {},
      z = 0,
      zs = {},
    }
    questions[key] = question
    for index = 1, #recordIds do
      Placements.watch(recordIds[index])
    end
  end
  byDistance[distance] = question

  answer(question, x, y, z)
  return question.isNear
end

---@param objects IDPresenceMap
---@param distance number
---@return boolean
function Objects.near(objects, distance) return isNear(objects, distance, listed) end

---@param patterns CellMatchPatterns
---@param distance number
---@return boolean
function Objects.nearMatch(patterns, distance) return isNear(patterns, distance, matched) end

---@return boolean changed Whether any answer is another one than the last time.
function Objects.update()
  if next(questions) == nil then return false end

  local position, changed = gameSelf.position, false
  local x, y, z = position.x, position.y, position.z
  for _, question in next, questions do
    answer(question, x, y, z)
    if question.isNear ~= question.told then
      question.told, changed = question.isNear, true
    end
  end
  return changed
end

return Objects
