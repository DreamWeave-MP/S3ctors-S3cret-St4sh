---@module 'doc.s3maphoreTypes'
---@omw-context player

---How many people are around the player, counted again every second.

local Placements = require 'scripts.s3.music.placements'
local core = require 'openmw.core'
local gameSelf = require 'openmw.self'
local nearby = require 'openmw.nearby'
local types = require 'openmw.types'

local setmetatable = setmetatable

local CountPeriod = 1
-- How much farther than it takes to be counted people have to go to not be.
local LeaveFactor = 1.1

local People = {}

---By how many are asked for, and then within what distance.
---@type table<integer, table<number, S3maphoreCrowdQuestion>>
local asked = {}
---@type S3maphoreCrowdQuestion[]
local questions = {}

local countedAt, countedRevision = 0, -1

---@return nil
local function count()
  local IsDead, IsNPC = types.Actor.isDead, types.NPC.objectIsInstance
  local actors, here, selfId = nearby.actors, gameSelf.position, gameSelf.id

  for index = 1, #questions do
    questions[index].count = 0
  end
  for index = 1, #actors do
    local actor = actors[index]
    if IsNPC(actor) and actor.id ~= selfId and not IsDead(actor) then
      local squared = (actor.position - here):length2()
      for position = 1, #questions do
        local question = questions[position]
        local reach = question.isCrowd and question.leave or question.distance
        if squared <= reach * reach then question.count = question.count + 1 end
      end
    end
  end
  for index = 1, #questions do
    local question = questions[index]
    question.isCrowd = question.count >= question.people
  end
end

---Count again when it is time to, or the player is somewhere else.
---@return nil
local function refresh()
  local now, revision = core.getSimulationTime(), Placements.revision()
  if revision == countedRevision and now - countedAt < CountPeriod and now >= countedAt then
    return
  end
  countedAt, countedRevision = now, revision
  count()
end

---@param people integer
---@param distance number
---@return boolean
function People.nearby(people, distance)
  local byDistance = asked[people]
  if not byDistance then
    byDistance = {}
    asked[people] = byDistance
  end

  local question = byDistance[distance]
  if not question then
    question = {
      count = 0,
      distance = distance,
      isCrowd = false,
      leave = distance * LeaveFactor,
      people = people,
      told = false,
    }
    byDistance[distance] = question
    questions[#questions + 1] = question
    countedRevision = -1
  end

  refresh()
  return question.isCrowd
end

---@return boolean changed Whether any answer is another one than the last time.
function People.update()
  if #questions == 0 then return false end

  refresh()
  local changed = false
  for index = 1, #questions do
    local question = questions[index]
    if question.isCrowd ~= question.told then
      question.told, changed = question.isCrowd, true
    end
  end
  return changed
end

return People
