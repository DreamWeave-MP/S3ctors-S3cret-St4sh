---@module 'doc.s3maphoreTypes'
---@omw-context player

---Which place of music markers the player is in, and whether near the middle of one of them. Outdoors
---height does not count, so a place is what it is on a map, for a hill in it and for someone who flies
---over it. Indoors it does, to tell floors from each other, and a marker is for the whole cell. A spot
---the player made reaches just as far as they said, also indoors.

local core = require 'openmw.core'
local gameSelf = require 'openmw.self'

local LoadProblems = require 'scripts.s3.music.loadProblems'
local MusicMarkers = require 'scripts.s3.music.musicMarkers'
local MusicSpots = require 'scripts.s3.music.musicSpots'
local Placements = require 'scripts.s3.music.placements'
local PlaylistState = require 'scripts.s3.music.playlistState'
---@type { PLACE: S3maphoreStateChangedFlag }
local StateFlags = require 'scripts.s3.music.enum.stateChangedFlags'
local Text = require 'scripts.s3.music.text'

local Abs, Floor, Huge, Sqrt, StrFormat = math.abs, math.floor, math.huge, math.sqrt, string.format

local GetSimulationTime = core.getSimulationTime

local CellSize = 8192
-- The cells around the player's are looked through, which is what any marker can count on.
local FarthestOutdoors = CellSize
-- How much farther it is out of a place than into it, for one who walks along the edge.
local Slack = 1.1
local CenterShare = 0.5
-- Added to how far others reach, which puts them behind any spot of the player's own.
local BehindOwn = 1e6
-- In seconds of the clock: nobody looks between two songs, and the next one is picked right after.
local PollInterval = 0.1

local MusicPlaces = {}

-- The markers to choose from, and the cell they were looked up for.
---@type S3maphorePlacedMarker[]
local nearby = {}
---@type string?
local nearbyCell
local isOutdoors = false
local revision, spotRevision, nextPoll = 0, 0, 0

-- What playlists were last picked for.
---@type string?
local knownPlace
local knownCenter = false

-- Mistakes in where markers stand, each said once.
---@type table<string, true>
local told = {}

---@param recordId string
---@param reason string
---@return nil
local function report(recordId, reason)
  if told[recordId] then return end
  told[recordId] = true
  LoadProblems.add(recordId, reason)
end

---Have every marker looked for.
---@return nil
function MusicPlaces.watch()
  local all = MusicMarkers.all()
  for index = 1, #all.markers do
    Placements.watch(all.markers[index].recordId)
  end
  for index = 1, #all.templates do
    Placements.watch(all.templates[index])
  end
end

---@param placement S3maphorePlacement
---@return string
local function squareOf(placement)
  return StrFormat('%d, %d', Floor(placement.x / CellSize), Floor(placement.y / CellSize))
end

---Whether a marker is too far away to have been looked for from a cell.
---@param marker S3maphorePlacedMarker
---@param cell openmw.core.LCell
---@return boolean
local function isOutOfSight(marker, cell)
  return Abs(Floor(marker.x / CellSize) - cell.gridX) > 1
    or Abs(Floor(marker.y / CellSize) - cell.gridY) > 1
end

---@return nil
local function readPlacements()
  local cell = gameSelf.cell --[[@as openmw.core.LCell]]
  local before, wasOutdoors = nearby, isOutdoors
  nearby, nearbyCell, isOutdoors = {}, cell.id, cell.isExterior
  revision, spotRevision = Placements.revision(), MusicSpots.revision()

  local space = MusicSpots.spaceOf(cell)
  MusicSpots.each(function(spot, isOwn)
    if spot.space ~= space then return end
    nearby[#nearby + 1] = {
      isOwn = isOwn,
      isSpot = true,
      place = spot.id,
      radius = spot.radius,
      x = spot.x,
      y = spot.y,
      z = spot.z,
    }
  end)

  local all = MusicMarkers.all()
  for index = 1, #all.markers do
    local marker = all.markers[index]
    local placements = Placements.of(marker.recordId)
    for placementIndex = 1, #placements do
      local placement = placements[placementIndex]
      local radius = marker.radius * placement.scale
      if isOutdoors and radius > FarthestOutdoors then
        report(marker.recordId, Text('MarkerReach', { most = FarthestOutdoors }))
        radius = FarthestOutdoors
      end
      nearby[#nearby + 1] = {
        place = marker.place,
        radius = radius,
        x = placement.x,
        y = placement.y,
        z = placement.z,
      }
    end
  end

  -- The place someone is in reaches a little farther than its markers are looked for.
  if isOutdoors and wasOutdoors then
    for index = 1, #before do
      local marker = before[index]
      if
        not marker.isSpot
        and marker.place == PlaylistState.musicPlace
        and isOutOfSight(marker, cell)
      then
        nearby[#nearby + 1] = marker
      end
    end
  end

  for index = 1, #all.templates do
    local placement = Placements.of(all.templates[index])[1]
    if placement then
      local where = isOutdoors and squareOf(placement) or PlaylistState.cellName
      report(placement.recordId, Text('MarkerBlank', { place = where }))
    end
  end
end

---@param marker S3maphorePlacedMarker
---@param position openmw.util.Vector3
---@return number
local function distanceTo(marker, position)
  local x, y = marker.x - position.x, marker.y - position.y
  local z = isOutdoors and 0 or marker.z - position.z
  return Sqrt(x * x + y * y + z * z)
end

---The place at a position. The player's own spots come first, whatever else is there. Then the smallest
---marker that reaches it wins, and then the nearest.
---@param position openmw.util.Vector3
---@return string?
local function placeAt(position)
  local current = PlaylistState.musicPlace
  local best, bestDistance, bestRadius
  for index = 1, #nearby do
    local marker = nearby[index]
    local distance = distanceTo(marker, position)
    if marker.place == current then distance = distance / Slack end

    -- Indoors one that does not reach is only used when no other does.
    local isForAll = not isOutdoors and not marker.isSpot
    local radius = distance <= marker.radius and marker.radius or isForAll and Huge or nil
    if radius and not marker.isOwn then radius = radius + BehindOwn end
    if
      radius
      and (not best or radius < bestRadius or radius == bestRadius and distance < bestDistance)
    then
      best, bestDistance, bestRadius = marker.place, distance, radius
    end
  end
  return best
end

---Whether a position is near the middle of a marker of a place.
---@param place string
---@param position openmw.util.Vector3
---@return boolean
local function isCenter(place, position)
  local wasThere = PlaylistState.atMarkerCenter and PlaylistState.musicPlace == place
  local share = wasThere and CenterShare * Slack or CenterShare
  for index = 1, #nearby do
    local marker = nearby[index]
    if marker.place == place and distanceTo(marker, position) <= marker.radius * share then
      return true
    end
  end
  return false
end

---@return nil
local function locate()
  local place, center = nil, false
  if #nearby > 0 then
    -- On the way to another cell, the markers and the position belong to different ones.
    if gameSelf.cell.id ~= nearbyCell then return end
    local position = gameSelf.position
    place = placeAt(position)
    center = place ~= nil and isCenter(place, position)
  end

  if place ~= PlaylistState.musicPlace then
    PlaylistState.musicPlace = place
    PlaylistState.musicPlaceSince = place and GetSimulationTime() or nil
  end
  PlaylistState.atMarkerCenter = center
end

---Take in what was seen in a new cell, before playlists are picked for it. A spot that was changed on
---the way to another cell waits for that, for the markers known by then are those of the last one.
---@return nil
local function refresh()
  if
    Placements.revision() == revision
    and (MusicSpots.revision() == spotRevision or gameSelf.cell.id ~= nearbyCell)
  then
    return
  end
  readPlacements()
  locate()
end

---The place the player is in, also while the game is paused.
---@return string? place
function MusicPlaces.current()
  refresh()
  return PlaylistState.musicPlace
end

---How far it is from the player to the edge of a place, or less than nothing for one who is not in it.
---Where it has several markers, it is the edge of the one that reaches farthest past the player.
---@param place string
---@return number? distance Nil for a place that is not around here, or that is a whole cell.
function MusicPlaces.edge(place)
  refresh()
  if gameSelf.cell.id ~= nearbyCell then return end

  local best
  local position = gameSelf.position
  for index = 1, #nearby do
    local marker = nearby[index]
    if marker.place == place then
      if not isOutdoors and not marker.isSpot then return end
      local left = marker.radius - distanceTo(marker, position)
      if not best or left > best then best = left end
    end
  end
  return best
end

---Whether the player is in one of some places.
---@param places IDPresenceMap
---@return boolean
function MusicPlaces.isIn(places)
  refresh()
  return places[PlaylistState.musicPlace] or false
end

---@return S3maphoreStateChangedFlag?
function MusicPlaces.update()
  refresh()

  if #nearby > 0 then
    local now = GetSimulationTime()
    if now >= nextPoll then
      nextPoll = now + PollInterval
      locate()
    end
  end

  if knownPlace == PlaylistState.musicPlace and knownCenter == PlaylistState.atMarkerCenter then
    return
  end
  knownPlace, knownCenter = PlaylistState.musicPlace, PlaylistState.atMarkerCenter
  return StateFlags.PLACE
end

return MusicPlaces
