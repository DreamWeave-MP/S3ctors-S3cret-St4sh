---@module 'doc.s3maphoreTypes'
---@omw-context global

---Music that comes from an object: a gramophone, a bard, a shrine. The player script says which
---records play what, the cells are looked through for their objects, and this plays on the ones that
---are near.
---
---A song is spoken by its object, the way voices are. That is the only sound in 3D the engine reads
---from the disk while it plays. Any other is decoded as a whole first, which holds the game up for a
---fifth of a second and keeps some 40 MB for each song.

local core = require 'openmw.core'
local types = require 'openmw.types'
local world = require 'openmw.world'

local MathHuge, MathMax, MathMin, Random, StrFormat, next, print =
  math.huge, math.max, math.min, math.random, string.format, next, print

local Players = world.players

-- More than this many songs at once are only noise.
local MostAtOnce = 2
-- Where a song starts and stops, as a share of the distance the engine lets voices be heard from.
-- About a tenth of its loudness is left where it stops.
local StartShare, StopShare = 0.4, 0.6
-- However large its marker is, a song never starts further away than this.
local FurthestStart = 0.8
-- Something that plays is only given up for something that is nearer by this much.
local Loyalty = 0.75
-- Seconds between two songs, and between the end of the score and the first.
local SongGap, Notice = 1, 0.5
-- An object gives up when this many songs in a row did not start, or all of them if it has more.
local MostFailures = 3

local WorldMusicians = {}

---What each record plays, or nil when nothing does.
---@type table<string, S3maphoreWorldSource>?
local sources

-- The objects of those records, as they were met.
---@type table<string, openmw.GObject>
local objects = {}
---@type table<string, S3maphoreWorldMusician>
local musicians = {}

-- Those in the cells around the player, and the ones to play now.
---@type S3maphoreWorldMusician[]
local present = {}
---@type S3maphoreWorldMusician[]
local chosen = {}
local scan = 0

-- The players whose score is quiet, those who were told that music is near, and those it is near to.
---@type table<string, boolean>
local listening, told, near = {}, {}, {}

---@type number
local hearing

---@type fun(object: openmw.GObject): boolean
local isSayActive
---@type fun(file: string, object: openmw.GObject)
local say
---@type fun(object: openmw.GObject)
local stopSay
---@type fun(): boolean
local isSoundEnabled
---@type fun(object: openmw.GObject): boolean
local isActor
---@type fun(object: openmw.GObject): boolean
local isDead

---@return nil
local function prepare()
  if say then return end
  local sound = core.sound
  isSayActive, isSoundEnabled, say, stopSay =
    sound.isSayActive, sound.isEnabled, sound.say, sound.stopSay
  isActor, isDead = types.Actor.objectIsInstance, types.Actor.isDead
  hearing = (core.getGMST 'fAudioVoiceDefaultMaxDistance' or 60)
    * (core.getGMST 'fAudioMaxDistanceMult' or 50)
end

---@param musician S3maphoreWorldMusician
---@return nil
local function stop(musician)
  musician.wait = Notice
  if not musician.track then return end
  musician.track = nil
  if musician.object:isValid() then stopSay(musician.object) end
end

---@param object openmw.GObject
---@return S3maphoreWorldMusician
local function hire(object)
  ---@type S3maphoreWorldMusician
  local musician = {
    failures = 0,
    isActor = isActor(object),
    isHeard = false,
    object = object,
    rank = MathHuge,
    recordId = object.recordId,
    scale = 1,
    scan = -1,
    wait = Notice,
  }
  musicians[object.id] = musician
  return musician
end

---Take note of an object the cells were looked through for.
---@param object openmw.GObject
---@return nil
function WorldMusicians.see(object)
  if sources and sources[object.recordId] then objects[object.id] = object end
end

---Play on an object from now on as well.
---@param object openmw.GObject
---@param scale number
---@return nil
local function join(object, scale)
  local source = sources and sources[object.recordId]
  if not source then return end
  local musician = musicians[object.id] or hire(object)
  if musician.scan == scan then return end
  musician.scan, musician.scale = scan, source.isSpeaker and scale or 1
  present[#present + 1] = musician
end

---Take note of an object that a script made or switched on, after the cells were looked through.
---@param object openmw.GObject
---@return nil
function WorldMusicians.meet(object)
  if not sources or not sources[object.recordId] then return end
  objects[object.id] = object
  join(object, object.scale)
end

---What the records play from now on.
---@param newSources table<string, S3maphoreWorldSource>
---@return nil
function WorldMusicians.setSources(newSources)
  prepare()
  sources = newSources
  for _, musician in next, musicians do
    musician.failures = 0
  end
end

---The distance to the nearest player who listens, and whether the object is one to hear at all.
---@param musician S3maphoreWorldMusician
---@return number? distance Nil when nobody listens to it.
local function distanceToListener(musician)
  local object, source = musician.object, sources and sources[musician.recordId]
  if
    not source
    or #source.tracks == 0
    or musician.failures >= MathMax(MostFailures, #source.tracks)
    or not object:isValid()
    or object.count < 1
    or not object.enabled
    or musician.isActor and isDead(object)
  then
    musician.isHeard = false
    return
  end

  local starts = hearing * MathMin(StartShare * musician.scale, FurthestStart)
  local reach = musician.isHeard and MathMin(starts * StopShare / StartShare, hearing) or starts

  local isHeard, nearest = false, nil
  for index = 1, #Players do
    local player = Players[index]
    if player.cell and player.cell:isInSameSpace(object) then
      local distance = (player.position - object.position):length()
      if distance <= reach then
        isHeard, near[player.id] = true, true
        if listening[player.id] then nearest = MathMin(nearest or MathHuge, distance) end
      end
    end
  end
  musician.isHeard = isHeard
  return nearest
end

---@param musician S3maphoreWorldMusician
---@param source S3maphoreWorldSource
---@return nil
local function startSong(musician, source)
  local tracks, last = source.tracks, musician.index or 0
  local index = last % #tracks + 1
  if source.randomize then
    index = Random(#tracks)
    if index == last then index = last % #tracks + 1 end
  end

  musician.index, musician.track, musician.sounded = index, tracks[index], false
  say(tracks[index], musician.object)
end

---@param musician S3maphoreWorldMusician
---@param source S3maphoreWorldSource
---@return nil
local function noteFailure(musician, source)
  musician.failures = musician.failures + 1
  print(StrFormat('[ S3MAPHORE ]: %s cannot play %s', musician.recordId, musician.track))
  if musician.failures ~= MathMax(MostFailures, #source.tracks) then return end

  local failure = { recordId = musician.recordId, track = musician.track }
  for index = 1, #Players do
    Players[index]:sendEvent('S3maphoreWorldMusicFailed', failure)
  end
end

---@param musician S3maphoreWorldMusician
---@param elapsed number
---@return nil
local function play(musician, elapsed)
  ---@cast sources -nil
  local source = sources[musician.recordId]
  if musician.track then
    if isSayActive(musician.object) then
      musician.sounded, musician.failures = true, 0
      return
    end
    if not musician.sounded then noteFailure(musician, source) end
    musician.track, musician.wait = nil, SongGap
    return
  end

  musician.wait = musician.wait - elapsed
  if musician.wait > 0 then return end
  -- Someone who is talking finishes first.
  if musician.isActor and isSayActive(musician.object) then return end
  startSong(musician, source)
end

---@param musician S3maphoreWorldMusician
---@return boolean
local function isChosen(musician)
  for index = 1, #chosen do
    if chosen[index] == musician then return true end
  end
  return false
end

---Keep the nearest few, in order.
---@param musician S3maphoreWorldMusician
---@return nil
local function choose(musician)
  local position = #chosen + 1
  while position > 1 and chosen[position - 1].rank > musician.rank do
    chosen[position] = chosen[position - 1]
    position = position - 1
  end
  chosen[position] = musician
  chosen[MostAtOnce + 1] = nil
end

---Go on playing, start or stop, and tell every player whether there is music near them.
---@param elapsed number Seconds since the last time.
---@return nil
function WorldMusicians.poll(elapsed)
  if not present[1] and next(near) == nil then return end
  if not isSoundEnabled() then return end

  for playerId in next, near do
    near[playerId] = false
  end
  for index = #chosen, 1, -1 do
    chosen[index] = nil
  end

  for index = 1, #present do
    local musician = present[index]
    local distance = distanceToListener(musician)
    if distance then
      musician.rank = musician.track and distance * Loyalty or distance
      choose(musician)
    end
  end
  for index = 1, #present do
    local musician = present[index]
    if isChosen(musician) then
      play(musician, elapsed)
    else
      stop(musician)
    end
  end

  for index = 1, #Players do
    local player = Players[index]
    local isNear = near[player.id] == true
    if isNear ~= (told[player.id] == true) then
      told[player.id] = isNear
      player:sendEvent('S3maphoreWorldMusicNear', isNear)
    end
    if not isNear then near[player.id] = nil end
  end
end

---Whether the score of a player is quiet, so that they can listen.
---@param data S3maphoreWorldListener
---@return nil
function WorldMusicians.setListener(data)
  listening[data.player.id] = data.isListening
  -- Nothing else is done while the game is paused, and a song has to stop then as well.
  if not data.isListening then WorldMusicians.poll(0) end
end

---The objects of watched records there are now, once the cells were looked through.
---@param placements S3maphorePlacement[]
---@return nil
function WorldMusicians.setPlacements(placements)
  if not sources then return end

  scan, present = scan + 1, {}
  for index = 1, #placements do
    local placement = placements[index]
    local object = objects[placement.id]
    if object then join(object, placement.scale) end
  end
  for _, musician in next, musicians do
    if musician.scan ~= scan then
      -- Someone who walks along with the player is not in the cell they were found in any more.
      if musician.isHeard and musician.isActor then
        musician.scan = scan
        present[#present + 1] = musician
      else
        stop(musician)
        musician.isHeard = false
      end
    end
  end

  WorldMusicians.poll(0)
end

return WorldMusicians
