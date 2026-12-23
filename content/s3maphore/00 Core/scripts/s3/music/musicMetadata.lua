---@omw-context player

local markup = require 'openmw.markup'

local normalizePath = require 'scripts.s3.normalizePath'

local gameSelf = require 'openmw.self'

local musicUtil = require 'scripts.s3.music.util'

local error, next, StrFormat, StrMatch, type, unpack =
  error, next, string.format, string.match, type, unpack or table.unpack

---@type table<string, S3maphoreTrackMetadata>
--- Keys are lowercased VFS paths.
local Tracks = {}

---@type table<string, S3maphorePlaylistMetadata>
--- Keys are lowercased playlist IDs.
local Playlists = {}

---@type table<string, S3maphorePlaylistSet>
--- Keys are set IDs.
local Sets = {}

---@type table<string, string>
--- The set each playlist belongs to. Keys are lowercased playlist IDs.
local SetOfPlaylist = {}

---What the metadata files say.
local Loaded = { playlists = {}, tracks = {} }
---What the player changed of it, by field. False is a field that was cleared.
---@type table<S3maphoreMetadataKind, table<string, table<string, string|number|false>>>
local Edits = { playlists = {}, tracks = {} }
---What everyone sees: the one with the other on top.
local Current = { playlists = Playlists, tracks = Tracks }

local Fields = {
  album = 'string',
  artist = 'string',
  composer = 'string',
  description = 'string',
  genre = 'string',
  license = 'string',
  source = 'string',
  title = 'string',
  year = 'number',
}
local SaveVersion = 1

local revision = 0

---@type { [1]: string, [2]: type, [3]: boolean? }[]
local SetFields = {
  { 'id', 'string', true },
  { 'title', 'string', true },
  { 'description', 'string' },
  { 'enabled', 'boolean' },
  { 'group', 'string' },
  { 'needs', 'table' },
  { 'replaces', 'table' },
}

--- Read which set a file's playlists belong to: a table that describes it, or the ID of one that
--- another file describes.
---@param rawSet any
---@param yamlFile string
---@return string? setId
local function loadSet(rawSet, yamlFile)
  if rawSet == nil or type(rawSet) == 'string' then return rawSet end

  if type(rawSet) ~= 'table' then
    error(StrFormat('Invalid metadata file %s: set must be a table or the ID of a set', yamlFile))
  end

  for index = 1, #SetFields do
    local field, fieldType, required = unpack(SetFields[index])
    local value = rawSet[field]
    if value == nil and required or value ~= nil and type(value) ~= fieldType then
      error(
        StrFormat('Invalid metadata file %s: set \'%s\' must be a %s', yamlFile, field, fieldType)
      )
    end
  end

  local needs = rawSet.needs or {}
  for index = 1, #needs do
    local need = needs[index]
    if
      type(need) ~= 'table'
      or type(need.name) ~= 'string'
      or need.link ~= nil and type(need.link) ~= 'string'
    then
      error(
        StrFormat('Invalid metadata file %s: set \'needs\' must list names and links', yamlFile)
      )
    end
  end

  Sets[rawSet.id] = musicUtil.makeReadOnly(rawSet)
  return rawSet.id
end

--- Normalize a YAML value into a metadata table.
--- String values become { title = value }.
--- Table values are validated and stored as-is.
---@param rawValue string|table
---@return S3maphoreMusicMetadataBase
local function normalizeMetadata(rawValue)
  if type(rawValue) == 'string' then return { title = rawValue } end

  if type(rawValue) ~= 'table' then
    error(StrFormat('Invalid metadata type: expected string or table, got %s', type(rawValue)))
  end

  local title = rawValue.title
  if type(title) ~= 'string' then
    error(StrFormat('Metadata table \'title\' field must be a string, got %s', type(title)))
  end

  return rawValue
end

---The name of a file, without its folder and extension.
---@param path string
---@return string
local function fileTitle(path)
  local fileName = StrMatch(path, '([^/\\]+)$') or path
  return StrMatch(fileName, '^(.+)%.%w+$') or fileName
end

---Put together what the files say and what the player changed.
---@param kind S3maphoreMetadataKind
---@param key string
---@return nil
local function refresh(kind, key)
  local loaded, changes = Loaded[kind][key], Edits[kind][key]
  revision = revision + 1
  if not loaded and not changes then
    Current[kind][key] = nil
    return
  end

  local merged = {}
  for field, value in next, loaded or {} do
    merged[field] = value
  end
  for field, value in next, changes or {} do
    merged[field] = value or nil
  end
  merged.title = merged.title or kind == 'tracks' and fileTitle(key) or key
  Current[kind][key] = musicUtil.makeReadOnly(merged, false, false)
end

--- Load a YAML file from Playlists/ and merge its data.
--- Both the "playlists" and "tracks" sections support string-or-table values
--- (string is normalized to { title = string }).
--- Throws on malformed YAML or metadata shapes.
---
--- Note: duplicate playlist/track keys across multiple YAML files are
--- resolved by last-writer-wins, where the order is alphabetical.
---@param yamlFile string VFS path
---@param text? string What it says, if that is only a part of the file.
local function loadYamlFile(yamlFile, text)
  ---@type table<string, any>?
  local data = text and markup.decodeYaml(text) or markup.loadYaml(yamlFile)
  if type(data) ~= 'table' then
    error(
      StrFormat(
        'Failed to load metadata file %s: expected a YAML table, got %s',
        yamlFile,
        type(data)
      )
    )
  end

  local setId = loadSet(data.set, yamlFile)

  ---@type table<string, string|table>?
  local playlistSection = data.playlists
  if playlistSection ~= nil and type(playlistSection) ~= 'table' then
    error(StrFormat('Invalid metadata file %s: playlists must be a table', yamlFile))
  end

  if type(playlistSection) == 'table' then
    for playlistId, rawMetadata in next, playlistSection do
      local meta, key = normalizeMetadata(rawMetadata), normalizePath(playlistId)
      ---@cast meta S3maphorePlaylistMetadata

      if Loaded.playlists[key] then
        musicUtil.debugLog('%s Overriding playlist metadata: %s', yamlFile, key)
      end

      Loaded.playlists[key] = meta
      refresh('playlists', key)
      if setId then SetOfPlaylist[key] = setId end
    end
  end

  ---@type table<string, string|table>?
  local trackSection = data.tracks
  if trackSection ~= nil and type(trackSection) ~= 'table' then
    error(StrFormat('Invalid metadata file %s: tracks must be a table', yamlFile))
  end

  if type(trackSection) == 'table' then
    for trackPath, rawMetadata in next, trackSection do
      local meta, key =
        normalizeMetadata(rawMetadata), normalizePath(musicUtil.trackPath(trackPath))
      ---@cast meta S3maphoreTrackMetadata

      if Loaded.tracks[key] then
        musicUtil.debugLog('%s Overriding track metadata: %s', yamlFile, key)
      end

      Loaded.tracks[key] = meta
      refresh('tracks', key)
    end
  end
end

--- Look up metadata for a single track by VFS path.
---@param vfsPath string Full VFS path to a track (e.g., "music/explore/morrowind title.mp3")
---@return S3maphoreTrackMetadata? Metadata table, or nil if unknown
local function getTrackMetadata(vfsPath) return Tracks[normalizePath(vfsPath)] end

--- Look up metadata for a playlist by playlist ID.
---@param playlistId string Playlist identifier (e.g., "Explore", "Battle")
---@return S3maphorePlaylistMetadata? Metadata table, or nil if unknown
local function getPlaylistMetadata(playlistId) return Playlists[normalizePath(playlistId)] end

--- Return a human-readable display name for a playlist.
--- Extracts the "title" field from playlist metadata,
--- falling back to the playlist ID if no metadata is registered.
---@param playlistId string
---@return string
local function getPlaylistDisplayName(playlistId)
  local metadata = Playlists[normalizePath(playlistId)]
  if metadata then return metadata.title end
  return playlistId
end

--- Return a human-readable name for a track: its title, or its file name without the extension.
---@param vfsPath string
---@return string
local function getTrackDisplayName(vfsPath)
  local metadata = Tracks[normalizePath(vfsPath)]
  if metadata then return metadata.title end
  return fileTitle(vfsPath)
end

---The key of a playlist ID or track path.
---@param kind S3maphoreMetadataKind
---@param id string
---@return string
local function keyOf(kind, id)
  return normalizePath(kind == 'tracks' and musicUtil.trackPath(id) or id)
end

---What can be edited of the details of a playlist or track. The table is the caller's to change.
---@param kind S3maphoreMetadataKind
---@param id string
---@param original? boolean Without the player's changes.
---@return S3maphoreDetails
local function getDetails(kind, id, original)
  local key, details = keyOf(kind, id), {}
  local loaded = Loaded[kind][key] or {}
  local changes = not original and Edits[kind][key] or {}
  for field, fieldType in next, Fields do
    local value = changes[field]
    if value == nil then value = loaded[field] end
    if type(value) == fieldType then details[field] = value end
  end
  return details
end

---What can be edited of what a metadata file says about one playlist or track.
---@param raw any
---@return S3maphoreDetails
local function readDetails(raw)
  local details = {}
  if type(raw) == 'string' then raw = { title = raw } end
  for field, fieldType in next, type(raw) == 'table' and Fields or {} do
    if type(raw[field]) == fieldType then details[field] = raw[field] end
  end
  return details
end

---Whether the player changed the details of a playlist or track.
---@param kind S3maphoreMetadataKind
---@param id string
---@return boolean
local function isEdited(kind, id) return Edits[kind][keyOf(kind, id)] ~= nil end

---Change the details of a playlist or track. What is as the files have it is not kept.
---@param kind S3maphoreMetadataKind
---@param id string
---@param details S3maphoreDetails
---@return nil
local function setDetails(kind, id, details)
  local key, original = keyOf(kind, id), getDetails(kind, id, true)
  local changes = {}
  for field in next, Fields do
    -- Everything has a title, so clearing it is going back to the one it came with.
    if details[field] ~= original[field] and (details[field] ~= nil or field ~= 'title') then
      changes[field] = details[field] or false
    end
  end
  Edits[kind][key] = next(changes) ~= nil and changes or nil
  refresh(kind, key)
  gameSelf:sendEvent('S3maphoreMetadataChanged', { id = id, kind = kind })
end

---What the player changed, for the saved game.
---@return S3maphoreMetadataSave
local function save()
  return { version = SaveVersion, playlists = Edits.playlists, tracks = Edits.tracks }
end

---Take in what a saved game kept. Anything it should not hold is left out.
---@param data any
---@return nil
local function load(data)
  if type(data) ~= 'table' or data.version ~= SaveVersion then return end
  for kind, edits in next, Edits do
    for key, saved in next, type(data[kind]) == 'table' and data[kind] or {} do
      local changes = {}
      for field, value in next, type(saved) == 'table' and saved or {} do
        if value == false or type(value) == Fields[field] then changes[field] = value end
      end
      if type(key) == 'string' and next(changes) ~= nil then
        edits[key] = changes
        refresh(kind, key)
      end
    end
  end
end

--- Look up the set a playlist belongs to.
---@param playlistId string
---@return string? setId
local function getPlaylistSet(playlistId) return SetOfPlaylist[normalizePath(playlistId)] end

--- Look up what describes a set.
---@param setId string
---@return S3maphorePlaylistSet?
local function getSet(setId) return Sets[setId] end

--- Iterate over all sets. Each iteration yields (set ID, set).
---@return fun(state: table<string, S3maphorePlaylistSet>, key: string?): string, S3maphorePlaylistSet iter
---@return table<string, S3maphorePlaylistSet> state
---@return nil initIndex
local function iterSets() return next, Sets, nil end

--- Iterate over all registered playlists.
--- Each iteration yields (lowercased playlistId, metadata).
---@return fun(state: table<string, S3maphorePlaylistMetadata>, key: string?): string, S3maphorePlaylistMetadata iter
---@return table<string, S3maphorePlaylistMetadata> state
---@return nil initIndex
local function iterPlaylists() return next, Playlists, nil end

--- Iterate over all registered tracks.
--- Each iteration yields (lowercased vfsPath, metadata).
---@return fun(state: table<string, S3maphoreTrackMetadata>, key: string?): string, S3maphoreTrackMetadata iter
---@return table<string, S3maphoreTrackMetadata> state
---@return nil initIndex
local function iterTracks() return next, Tracks, nil end

---@type S3maphoreMusicMetadataRegistry
local MetadataRegistry = {
  getDetails = getDetails,
  getPlaylistDisplayName = getPlaylistDisplayName,
  getPlaylistMetadata = getPlaylistMetadata,
  getPlaylistSet = getPlaylistSet,
  getSet = getSet,
  getTrackDisplayName = getTrackDisplayName,
  getTrackMetadata = getTrackMetadata,
  isEdited = isEdited,
  iterPlaylists = iterPlaylists,
  iterSets = iterSets,
  iterTracks = iterTracks,
  load = load,
  loadYamlFile = loadYamlFile,
  readDetails = readDetails,
  revision = function() return revision end,
  save = save,
  setDetails = setDetails,
}

return MetadataRegistry
