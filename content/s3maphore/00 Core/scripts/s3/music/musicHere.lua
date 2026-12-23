---@module 'doc.s3maphoreTypes'
---@omw-context player

---Gives the place the player is in its music: a playlist to borrow from, or a folder. What comes of it
---is a playlist like any other. Nothing here draws anything.

local gameSelf = require 'openmw.self'
local vfs = require 'openmw.vfs'

local AskedPlaces = require 'scripts.s3.music.askedPlaces'
local Catalog = require 'scripts.s3.music.playlistCatalog'
local Choices = require 'scripts.s3.music.playlistEditor.choices'
local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local MusicManager = require 'scripts.s3.music.musicManager'
local MusicMarkers = require 'scripts.s3.music.musicMarkers'
local MusicPlaces = require 'scripts.s3.music.musicPlaces'
local MusicSpots = require 'scripts.s3.music.musicSpots'
local Player = require 'scripts.s3.music.player'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local PlaylistPriority = require 'doc.playlistPriority'
local Text = require 'scripts.s3.music.text'
local isTrack = require('scripts.s3.music.util').isTrack
local placeAnswers = require 'scripts.s3.music.placeAnswers'

local MathMax, StrFormat, StrLower, StrMatch, TableSort, next =
  math.max, string.format, string.lower, string.match, table.sort, next

local MusicFolder = 'music/'
local Registry = MusicManager.playlistMetadata

-- What the player asked for here comes before what mods have for the same place, and a small place
-- before the larger ones it is in.
local Priorities = {
  spot = PlaylistPriority.Marker - 12,
  marker = PlaylistPriority.Marker - 11,
  place = PlaylistPriority.Marker - 10,
  town = PlaylistPriority.TimeOfDay - 10,
  region = PlaylistPriority.TimeOfDay - 5,
}

local MusicHere = {}

---What the place the player is in is called.
---@return string
function MusicHere.name()
  local around = placeAnswers()
  local first = around[1]
  if first and first.kind == 'marker' then first = around[2] or first end
  return first and first.name or ConditionTree.titled(gameSelf.cell.id)
end

---@param id string
---@return string
local function nameOf(id) return Registry.getPlaylistDisplayName(id) end

---The rule for a spot.
---@param id string
---@return S3maphoreConditionNode
local function near(id) return PlaylistConditions.rule('musicMarker', { id }) end

---Where the music can be for: a spot of the player's own that they are in, a new one, or what else is
---around them.
---@return S3maphorePlaceAnswer[]
function MusicHere.answers()
  local result = {}
  local place = MusicPlaces.current()
  local spot = place and MusicSpots.isOwn(place) and MusicSpots.get(place)
  if spot then
    result[1] =
      { kind = 'spot', label = spot.name, name = spot.name, rule = near(spot.id), spot = spot.id }
  end
  result[#result + 1] = { kind = 'spot', label = Text 'AroundHere', name = MusicHere.name() }

  local around = placeAnswers()
  for index = 1, #around do
    if not spot or around[index].kind ~= 'marker' then result[#result + 1] = around[index] end
  end
  return result
end

---Go through the playlists the player made.
---@param visit fun(id: string, entry: S3maphorePlaylistEditorWorking)
---@return nil
local function eachOwn(visit)
  local ids = Catalog.ids()
  for index = 1, #ids do
    local record = Catalog.view(ids[index])
    local entry = record and not record.diagnostic and record.entry
    if entry and entry.kind == 'user' and entry.condition and entry.condition.root then
      visit(ids[index], entry)
    end
  end
end

---The player's own playlist for a place, with no other rule in it.
---@param answer S3maphorePlaceAnswer
---@return string? id
function MusicHere.playlistFor(answer)
  if not answer.rule then return end
  local wanted, found = PlaylistConditions.serialize(PlaylistConditions.all { answer.rule }), nil
  eachOwn(function(id, entry)
    if not found and Catalog.equals(entry.condition, wanted) then found = id end
  end)
  return found
end

---@param path string
---@return string
local function folderOf(path) return StrMatch(path, '^(.*)/') or '' end

---@type { revision: integer, items: S3maphoreMusicChoice[] }?
local offered

---What can be played here: every playlist that has songs, and then the folders with songs that are in
---none of them.
---@return S3maphoreMusicChoice[]
function MusicHere.music()
  local revision = Catalog.revision()
  if offered and offered.revision == revision then return offered.items end

  local items, isUsed = {}, {}
  for id, playlist in next, MusicManager.registeredPlaylists do
    if next(playlist.tracks) ~= nil then
      for index = 1, #playlist.tracks do
        isUsed[StrLower(playlist.tracks[index])] = true
      end
      if not playlist.trigger and playlist.active then
        items[#items + 1] = { label = nameOf(id), lender = id }
      end
    end
  end

  local folders = {}
  for path in vfs.pathsWithPrefix(MusicFolder) do
    if isTrack(path) and not isUsed[StrLower(path)] then
      local folder = folderOf(path)
      local songs = folders[folder]
      if not songs then
        songs = {}
        folders[folder] = songs
        items[#items + 1] = {
          folder = folder,
          label = StrFormat('%s/', folder:sub(#MusicFolder + 1)),
          tracks = songs,
        }
      end
      songs[#songs + 1] = path
    end
  end

  ---@param left S3maphoreMusicChoice
  ---@param right S3maphoreMusicChoice
  ---@return boolean
  TableSort(items, function(left, right)
    if (left.lender == nil) ~= (right.lender == nil) then return left.lender ~= nil end
    if left.label == right.label then return (left.lender or '') < (right.lender or '') end
    return StrLower(left.label) < StrLower(right.label)
  end)
  offered = { items = items, revision = revision }
  return items
end

---Whether a playlist the player made here has this music.
---@param id string
---@param choice S3maphoreMusicChoice
---@return boolean
function MusicHere.plays(id, choice)
  local entry = Catalog.entry(id)
  local properties = entry and entry.properties
  if not properties then return false end
  local lenders = properties.fallback and properties.fallback.playlists
  if choice.lender then return lenders ~= nil and lenders[1] == choice.lender end
  local first = properties.tracks and properties.tracks[1]
  return first ~= nil and folderOf(first) == choice.folder
end

---A name like this one that neither a playlist nor a music marker has.
---@param name string
---@return string
local function freeName(name)
  local free, number, places = name, 1, MusicMarkers.all().places
  while not Catalog.canCreate(free) or places[StrLower(free)] or MusicSpots.get(StrLower(free)) do
    number = number + 1
    free = StrFormat('%s %d', name, number)
  end
  return free
end

---Behind what the player made for some of the time at the same spot, such as only for the night.
---@param answer S3maphorePlaceAnswer
---@return number
local function priorityFor(answer)
  local priority = Priorities[answer.kind]
  if answer.spot then
    eachOwn(function(_, entry)
      if AskedPlaces.needs(entry.condition.root, answer.spot) then
        priority = MathMax(priority, entry.properties.priority + 1)
      end
    end)
  end
  return priority
end

---Start what belongs here now, unless that is what plays.
---@param id? string
---@return nil
local function hear(id)
  Player.stop()
  local current = MusicManager.currentPlaylist
  if not id or not current or current.id ~= id then MusicManager.requestSkip() end
end

---Have music play at a place from now on. It is saved, and is the open playlist after that.
---@param session S3maphorePlaylistEditorSession
---@param answer S3maphorePlaceAnswer
---@param choice S3maphoreMusicChoice
---@param radius number For a new spot.
---@return string? problem
function MusicHere.pick(session, answer, choice, radius)
  local id, spot = MusicHere.playlistFor(answer), nil
  if id then
    session.open(id)
  else
    local name = freeName(answer.name)
    local rule = answer.rule
    if not rule then
      spot = MusicSpots.here(name, name, radius)
      rule = near(spot.id)
    end
    local problem = session.create(name, 'Explore', PlaylistConditions.all { rule })
    if problem then return problem end
    session.working.properties.priority = priorityFor(answer)
  end

  local properties = session.working.properties
  properties.active, properties.randomize = true, true
  if choice.lender then
    properties.tracks = {}
    properties.fallback = { playlistChance = 1, playlists = { choice.lender } }
  else
    properties.tracks, properties.fallback = Catalog.copy(choice.tracks), nil
  end

  if spot then MusicSpots.add(spot) end
  local saved, problem = session.save()
  if not saved then
    if spot then MusicSpots.remove(spot.id) end
    return problem
  end
  hear(session.id)
end

---Take away what the player made for a place, a spot with everything that only plays there.
---@param session S3maphorePlaylistEditorSession
---@param answer S3maphorePlaceAnswer
---@return nil
function MusicHere.remove(session, answer)
  local gone = {}
  if answer.spot then
    eachOwn(function(id, entry)
      if AskedPlaces.needs(entry.condition.root, answer.spot) then gone[#gone + 1] = id end
    end)
    MusicSpots.remove(answer.spot)
  else
    gone[1] = MusicHere.playlistFor(answer)
  end
  for index = 1, #gone do
    Catalog.delete(gone[index])
    Registry.setDetails(
      'playlists',
      gone[index],
      Registry.getDetails('playlists', gone[index], true)
    )
  end
  session.discard()
  hear()
end

---Call a place's playlist something else, and its spot too.
---@param session S3maphorePlaylistEditorSession
---@param answer S3maphorePlaceAnswer
---@param id string
---@param name string
---@return nil
function MusicHere.rename(session, answer, id, name)
  name = StrMatch(name, '^%s*(.-)%s*$')
  if name == '' then return end
  local details = Registry.getDetails('playlists', id)
  details.title = name
  Registry.setDetails('playlists', id, details)
  if answer.spot then MusicSpots.rename(answer.spot, name) end
  session.refresh()
end

---Forget the player's spots that no playlist asks for any more.
---@return nil
function MusicHere.tidy()
  local spots = MusicSpots.own()
  for index = #spots, 1, -1 do
    if not AskedPlaces.isAsked(Catalog, spots[index].id) then MusicSpots.remove(spots[index].id) end
  end
end

return MusicHere
