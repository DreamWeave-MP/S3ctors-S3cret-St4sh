---@omw-context player

local markup = require 'openmw.markup'

local normalizePath = require 'scripts.s3.normalizePath'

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

--- Load a YAML file from Playlists/ and merge its data.
--- Both the "playlists" and "tracks" sections support string-or-table values
--- (string is normalized to { title = string }).
--- Throws on malformed YAML or metadata shapes.
---
--- Note: duplicate playlist/track keys across multiple YAML files are
--- resolved by last-writer-wins, where the order is alphabetical.
---@param yamlFile string VFS path
local function loadYamlFile(yamlFile)
  ---@type table<string, any>?
  local data = markup.loadYaml(yamlFile)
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

      if Playlists[key] then
        musicUtil.debugLog('%s Overriding playlist metadata: %s', yamlFile, key)
      end

      Playlists[key] = musicUtil.makeReadOnly(meta, false, false)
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

      if Tracks[key] then musicUtil.debugLog('%s Overriding track metadata: %s', yamlFile, key) end

      Tracks[key] = musicUtil.makeReadOnly(meta)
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
  local fileName = StrMatch(vfsPath, '([^/\\]+)$') or vfsPath
  return StrMatch(fileName, '^(.+)%.%w+$') or fileName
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
  getPlaylistDisplayName = getPlaylistDisplayName,
  getPlaylistMetadata = getPlaylistMetadata,
  getPlaylistSet = getPlaylistSet,
  getSet = getSet,
  getTrackDisplayName = getTrackDisplayName,
  getTrackMetadata = getTrackMetadata,
  iterPlaylists = iterPlaylists,
  iterSets = iterSets,
  iterTracks = iterTracks,
  loadYamlFile = loadYamlFile,
}

return MetadataRegistry
