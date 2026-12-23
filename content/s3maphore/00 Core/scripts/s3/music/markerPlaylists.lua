---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlists that music markers make: those of the folder a marker names, or one that borrows from
---the playlist it names. The ID of a playlist comes before a folder, and a folder before a title, of
---which there are some for music that few have installed.

local Borrowing = require 'scripts.s3.music.borrowing'
local Catalog = require 'scripts.s3.music.playlistCatalog'
local FolderPlaylists = require 'scripts.s3.music.folderPlaylists'
local LoadProblems = require 'scripts.s3.music.loadProblems'
local MusicManager = require 'scripts.s3.music.musicManager'
local MusicMarkers = require 'scripts.s3.music.musicMarkers'
local MusicPlaces = require 'scripts.s3.music.musicPlaces'
local PlaylistPriority = require 'doc.playlistPriority'
local Text = require 'scripts.s3.music.text'
local When = require 'scripts.s3.music.playlistConditions.when'

local StrFormat, StrLower, next, type = string.format, string.lower, next, type

-- The first that has songs for where and when it is plays.
---@type S3maphoreFolderLayer[]
local Layers = {
  { name = 'inner', condition = When.atMarkerCenter() },
  { name = 'outer', condition = When.atMarkerCenter(false) },
  FolderPlaylists.TimeLayers[1],
  FolderPlaylists.TimeLayers[2],
}

---@param node S3maphoreConditionNode
---@param visit fun(place: string)
---@return nil
local function eachMarkerAsked(node, visit)
  if node.id == 'musicMarker' then
    local places = node.args[1]
    for index = 1, #places do
      visit(places[index])
    end
  end
  if node.child then eachMarkerAsked(node.child, visit) end
  for index = 1, node.children and #node.children or 0 do
    eachMarkerAsked(node.children[index], visit)
  end
end

---The places that other playlists ask for, and the playlists there are: by ID, as it is and in lower
---case, and by the title they came with, which is what the window shows.
---@return table<string, true> asked
---@return table<string, string> playlistIds
---@return table<string, string> titled In lower case.
local function readPlaylists()
  local all = MusicMarkers.all()
  local places, isNamed = all.places, #all.places + #all.strays > 0
  local asked, playlistIds, titled = {}, {}, {}

  local ids = Catalog.ids()
  for index = 1, #ids do
    local id = ids[index]
    local record = Catalog.view(id)
    ---@cast record -nil
    local source, entry = record.source, record.entry
    local isOwn = type(entry) == 'table' and entry.kind == 'user'
    -- Edits to a playlist that a marker is yet to make have no source either.
    if source or isOwn or record.transient then
      playlistIds[StrLower(id)], playlistIds[id] = id, id
      local details = isNamed and MusicManager.playlistMetadata.getDetails('playlists', id, true)
      local title = details and details.title
      if title and not titled[StrLower(title)] then titled[StrLower(title)] = id end
    end

    local edited = type(entry) == 'table' and entry.condition
    if edited and edited.root and not record.diagnostic then
      eachMarkerAsked(edited.root, function(place) asked[place] = true end)
    end
    if source and source.condition then
      eachMarkerAsked(source.condition.root, function(place)
        asked[place] = true
        if places[place] then return end
        LoadProblems.add(source.owner, Text('MarkerUnknown', { marker = place, playlist = id }))
      end)
    end
  end
  return asked, playlistIds, titled
end

---@param place S3maphoreMusicPlace
---@param lender string
---@param name string What the lender is called.
---@return S3maphorePlaylist
local function borrowing(place, lender, name)
  local registered = MusicManager.registeredPlaylists[lender]
  if registered and not Borrowing.hasSongs(registered) then
    LoadProblems.add(place.recordId, Text('MarkerSilent', { playlist = name }))
  end

  local isBattle = Catalog.categoryFor(lender) == 'Battle'
  return {
    condition = When.musicMarker { place.id },
    fallback = { playlistChance = 1, playlists = { lender } },
    id = StrFormat('%s (marker)', name),
    priority = isBattle and PlaylistPriority.BattleMarker or PlaylistPriority.Marker,
    tracks = {},
  }
end

---@param place S3maphoreMusicPlace
---@return S3maphorePlaylist[]
local function ofFolder(place)
  return FolderPlaylists.build {
    battlePriority = PlaylistPriority.BattleMarker,
    condition = When.musicMarker { place.id },
    folder = place.name,
    id = place.name,
    layers = Layers,
    priority = PlaylistPriority.Marker,
  }
end

---Say so when two layers leave no time for the songs in the rest of a folder.
---@param place S3maphoreMusicPlace
---@param playlists S3maphorePlaylist[]
---@return nil
local function reportCovered(place, playlists)
  local priorities, last = {}, 0
  for index = 1, #playlists do
    local playlist = playlists[index]
    priorities[playlist.id] = playlist.priority
    if playlist.priority > last then last = playlist.priority end
  end

  for index = 1, #Layers, 2 do
    local first, second = Layers[index].name, Layers[index + 1].name
    local hidesFrom = priorities[StrFormat('%s/%s', place.name, second)]
    if priorities[StrFormat('%s/%s', place.name, first)] and hidesFrom then
      if last > hidesFrom then
        LoadProblems.add(
          StrFormat('music/%s/', place.name),
          Text('MarkerCovered', { first = first, last = second })
        )
      end
      return
    end
  end
end

---@return S3maphoreSourcedPlaylist[]
local function playlists()
  MusicPlaces.watch()

  local all, result = MusicMarkers.all(), {}
  local asked, playlistIds, titled = readPlaylists()

  for index = 1, #all.places do
    local place = all.places[index]
    local lender = playlistIds[place.name] or playlistIds[place.id]
    local made = lender and { borrowing(place, lender, lender) } or ofFolder(place)
    if not lender then reportCovered(place, made) end

    if next(made) == nil then
      lender = titled[place.id]
      if lender then
        made = { borrowing(place, lender, place.name) }
      elseif not asked[place.id] then
        LoadProblems.add(place.recordId, Text('MarkerNothing', { name = place.name }))
      end
    end

    for playlistIndex = 1, #made do
      local playlist = made[playlistIndex]
      if playlistIds[playlist.id] then
        LoadProblems.add(place.recordId, Text('MarkerTaken', { playlist = playlist.id }))
      else
        playlistIds[playlist.id] = playlist.id
        result[#result + 1] = {
          origin = place.recordId,
          owner = StrFormat('markers/%s', place.id),
          playlist = playlist,
        }
      end
    end
  end

  for index = 1, #all.strays do
    local stray = all.strays[index]
    if playlistIds[stray.id] or titled[stray.id] or next(ofFolder(stray)) ~= nil then
      LoadProblems.add(stray.recordId, Text 'MarkerWrongId')
    end
  end
  return result
end

---@type S3maphorePlaylistSource
return { name = 'music markers', playlists = playlists }
