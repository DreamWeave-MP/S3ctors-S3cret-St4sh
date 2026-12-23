---@omw-context player

local isOpenMW = require 'scripts.s3.isOpenMW'

---@type PlaylistPriority
local PlaylistPriority = require 'doc.playlistPriority'
local StingerTriggers = require 'scripts.s3.music.stingerTriggers'
local tierOf = require 'scripts.s3.music.playlistTier'

local async, fileExists, musicSettings, pathsMatching, playlistsSection, signatureSection, storage, storageGet, vfs

local error, getmetatable, next, pairs, pcall, rawget, rawset, select, setmetatable, type =
  error, getmetatable, next, pairs, pcall, rawget, rawset, select, setmetatable, type

local Random, print, StrFormat, StrLower, StrMatch, StrSub, TableConcat, TableInsert, TableRemove, ToString =
  math.random,
  print,
  string.format,
  string.lower,
  string.match,
  string.sub,
  table.concat,
  table.insert,
  table.remove,
  tostring

local ReadOnlyMT = {
  __newindex = function(t) error(StrFormat('Write attempt to read-only table %s', t)) end,
  __metatable = false,
}

local StrictReadOnlyMT = {
  __index = function(inTable, key)
    local found = inTable[key]

    if found ~= nil then
      return found
    else
      error(StrFormat('Failed to locate key %s in table %s!', key, inTable), 2)
    end
  end,
  __newindex = function(inTable) error(StrFormat('Write attempt to read-only table %s', inTable)) end,
  __metatable = false,
}

local DebugEnable
if isOpenMW then
  async = require 'openmw.async'
  storage = require 'openmw.storage'
  vfs = require 'openmw.vfs'

  fileExists = vfs.fileExists
  musicSettings = storage.playerSection 'SettingsS3Music'
  pathsMatching = vfs.pathsWithPrefix
  playlistsSection = storage.playerSection 'S3MusicPlaylistsTrackOrder'
  playlistsSection:setLifeTime(storage.LIFE_TIME.GameSession)
  signatureSection = storage.playerSection 'S3MusicPlaylistTrackSignatures'
  signatureSection:setLifeTime(storage.LIFE_TIME.GameSession)
  storageGet = musicSettings.get

  DebugEnable = storageGet(musicSettings, 'DebugEnable')

  musicSettings:subscribe(async:callback(function(_, key)
    if key == 'DebugEnable' then DebugEnable = musicSettings:get 'DebugEnable' end
  end))
end

---@param message string
---@param ... any
local function debugLog(message, ...)
  if isOpenMW and not DebugEnable then return end

  local msg = select('#', ...) > 0 and StrFormat(message, ...) or message
  print(StrFormat('[ S3MAPHORE ]: %s', msg))
end

---@param root table
---@return table outTable
local function deepCopy(root, copies)
  copies = copies or {}
  if copies[root] then return copies[root] end

  local new = {}
  copies[root] = new
  for k, v in pairs(root) do
    local key = type(k) == 'table' and deepCopy(k, copies) or k
    local val = type(v) == 'table' and deepCopy(v, copies) or v
    new[key] = val
  end

  return setmetatable(new, getmetatable(root))
end

local function deepToString(root, maxDepth, prefix)
  prefix = prefix or ''

  local out = {}
  local outIndex = 1

  local indentCache = { prefix }

  local function write(str)
    out[outIndex] = str
    outIndex = outIndex + 1
  end

  local function childIndent(indent)
    local cached = indentCache[indent]
    if cached then return cached end

    cached = indent .. '  '
    indentCache[indent] = cached
    return cached
  end

  local function dump(value, depth, indent)
    local ok, iter, state = pcall(pairs, value)

    if depth < 0 or not ok then
      write(ToString(value))
      return
    end

    write(ToString(value))
    write ' {\n'

    local nextIndent = childIndent(indent)

    for k, v in iter, state do
      write(nextIndent)
      write(ToString(k))
      write ' = '
      dump(v, depth - 1, nextIndent)
      write ',\n'
    end

    write(indent)
    write '}'
  end

  dump(root, (maxDepth or 1) - 1, prefix)

  return TableConcat(out)
end

local function getPlaylistFilePaths()
  local result = {}
  for fileName in pathsMatching 'playlists/' do
    if fileName:find '%.lua$' then TableInsert(result, fileName) end
  end

  return result
end

--- Returns all recognized files (.lua, .yaml, .yml) under Playlists/.
--- Used by the coroutine loader. Does NOT replace getPlaylistFilePaths(),
--- which is kept for the public API and returns only .lua files.
local function getAllPlaylistFiles()
  local result = {}
  for fileName in pathsMatching 'playlists/' do
    local shortExt = StrSub(fileName, -4)
    if shortExt == '.lua' or shortExt == '.yml' or StrSub(fileName, -5) == '.yaml' then
      TableInsert(result, fileName)
    end
  end
  return result
end

-- What FFmpeg, as OpenMW builds it, can play. Anything else in a music folder is not a track.
local TrackExtensions = {
  aac = true,
  aif = true,
  aiff = true,
  flac = true,
  m4a = true,
  mp3 = true,
  oga = true,
  ogg = true,
  opus = true,
  wav = true,
  wma = true,
  xwm = true,
}

---@param path string
---@return boolean
local function isTrack(path)
  local extension = StrMatch(path, '%.(%w+)$')
  return extension ~= nil and TrackExtensions[StrLower(extension)] == true
end

-- The songs of stingers, which only a stinger finds by their folder.
local StingerFolder = 'music/stingers/'

---@param path string
---@param exclusions S3maphorePlaylistExclusions?
---@param forStinger boolean?
---@return string[]
local function getTracksFromDirectory(path, exclusions, forStinger)
  local result = {}

  for fileName in pathsMatching(path) do
    local includeTrack = isTrack(fileName)
      and (forStinger or StrSub(fileName, 1, #StingerFolder) ~= StingerFolder)

    if includeTrack and exclusions then
      local excludedPlaylists, excludedTracks = exclusions.playlists, exclusions.tracks

      if excludedPlaylists then
        --- Playlists must have a particular starting prefix in order to be excluded
        for i = 1, #excludedPlaylists do
          local playlistName = excludedPlaylists[i]
          playlistName = 'music/' .. StrLower(playlistName)

          if StrSub(fileName, 1, #playlistName) == playlistName then
            includeTrack = false
            break
          end
        end
      end

      if excludedTracks and includeTrack then
        -- Whereas specific track names can match more loosely, although it is recommended to try to match the path as closely as possible
        for i = 1, #exclusions.tracks do
          local trackName = exclusions.tracks[i]
          trackName = 'music/' .. StrLower(trackName)

          if StrMatch(fileName, trackName) then
            includeTrack = false
            break
          end
        end
      end
    end

    if includeTrack then TableInsert(result, fileName) end
  end

  return result
end

---A track's whole VFS path. Playlists may leave out the `music/` every one of them starts with.
---@param path string
---@return string
local function trackPath(path)
  local folder = StrLower(StrSub(path, 1, 6))
  if folder == 'music/' or folder == 'music\\' then return path end
  return StrFormat('music/%s', path)
end

---@param tracks string[]
---@return nil
local function completeTrackPaths(tracks)
  for index = 1, #tracks do
    tracks[index] = trackPath(tracks[index])
  end
end

---@param playlist S3maphorePlaylist
local function initMissingPlaylistFields(playlist, INTERRUPT)
  if type(playlist) ~= 'table' then error 'Can not register playlist: playlist must be a table' end

  StingerTriggers.complete(playlist)

  if not playlist.id or not playlist.priority then
    error 'Can not register playlist: \'id\' and \'priority\' are mandatory fields'
  end

  if type(playlist.id) ~= 'string' then
    error(
      StrFormat('Can not register playlist: \'id\' must be a string, got %s', type(playlist.id))
    )
  end

  if playlist.id == '' then error 'Can not register playlist: \'id\' must not be empty' end

  if type(playlist.priority) ~= 'number' or playlist.priority ~= playlist.priority then
    error(StrFormat('Can not register playlist %s: \'priority\' must be a number', playlist.id))
  end

  if
    playlist.priority > PlaylistPriority.Explore and playlist.priority ~= PlaylistPriority.Never
  then
    error(
      StrFormat(
        'Can not register playlist %s: priority %s is above PlaylistPriority.Explore',
        playlist.id,
        playlist.priority
      )
    )
  end

  if type(playlist.isValidCallback) ~= 'function' then
    error(StrFormat('Can not register playlist %s: \'isValidCallback\' is mandatory', playlist.id))
  end

  if playlist.interruptMode == nil then
    if playlist.priority == PlaylistPriority.Never then
      error(
        StrFormat(
          'Can not register playlist %s: PlaylistPriority.Never requires an explicit interruptMode',
          playlist.id
        )
      )
    end

    local tier = tierOf(playlist.priority)
    playlist.interruptMode = tier == 'Special' and INTERRUPT.Never
      or tier == 'Battle' and INTERRUPT.Other
      or INTERRUPT.Me
  end

  if
    playlist.interruptMode ~= INTERRUPT.Me
    and playlist.interruptMode ~= INTERRUPT.Other
    and playlist.interruptMode ~= INTERRUPT.Never
    and playlist.interruptMode ~= INTERRUPT.Override
  then
    error(
      StrFormat(
        'Can not register playlist %s: invalid interruptMode %s',
        playlist.id,
        ToString(playlist.interruptMode)
      )
    )
  end

  if playlist.silent == nil then playlist.silent = false end
  if type(playlist.silent) ~= 'boolean' then
    error(StrFormat('Can not register playlist %s: \'silent\' must be true or false', playlist.id))
  end

  if playlist.tracks then
    completeTrackPaths(playlist.tracks)
  elseif playlist.silent then
    playlist.tracks = {}
  else
    playlist.tracks = getTracksFromDirectory(
      StrFormat('music/%s/', playlist.id),
      playlist.exclusions,
      playlist.trigger ~= nil
    )
  end

  local fallback = playlist.fallback
  if fallback and fallback.tracks then completeTrackPaths(fallback.tracks) end

  if playlist.active == nil then playlist.active = true end

  if playlist.randomize == nil then playlist.randomize = false end

  if playlist.cycleTracks == nil then playlist.cycleTracks = true end

  if playlist.playOneTrack == nil then playlist.playOneTrack = false end
end

local function initTracksOrder(tracks, randomize)
  local tracksOrder = {}

  for i = #tracks, 1, -1 do
    if not fileExists(tracks[i]) then TableRemove(tracks, i) end
  end

  -- Tracks are taken from the end.
  for i = 1, #tracks do
    tracksOrder[i] = #tracks - i + 1
  end

  if randomize then
    --- This used to be the `shuffle` function but it annoyed me
    --- as it was an unnecessary call that wasn't part of the library and fucked up
    --- my alphabetization
    for i = #tracksOrder, 1, -1 do
      local j = Random(i)
      tracksOrder[i], tracksOrder[j] = tracksOrder[j], tracksOrder[i]
    end
  end

  return tracksOrder
end

local function makeTracksSignature(tracks, randomize)
  return TableConcat(tracks, '\0') .. '\0randomize=' .. tostring(randomize)
end

---@param deck S3maphorePlaylist[]
---@param playback S3maphorePlayback
---@param allows fun(playlistId: string): boolean
---@param canPlay fun(playlist: S3maphorePlaylist): boolean
---@return S3maphorePlaylist?
local function firstActivePlaylist(deck, playback, allows, canPlay)
  for i = 1, #deck do
    local playlist = deck[i]
    if
      playlist.active
      and canPlay(playlist)
      and allows(playlist.id)
      and playlist.isValidCallback(playback)
    then
      return playlist
    end
  end
end

---@param specialPlaylists S3maphorePlaylist[]
---@param playback S3maphorePlayback
---@param activePlaydeck S3maphorePlaylist[] sorted deck for the current combat state
---@param allows fun(playlistId: string): boolean Whether the set a playlist is in is switched on
---@param canPlay fun(playlist: S3maphorePlaylist): boolean Whether it has a song to play, or is silent on purpose
---@return S3maphorePlaylist?
local function getActivePlaylistByPriority(
  specialPlaylists,
  playback,
  activePlaydeck,
  allows,
  canPlay
)
  return firstActivePlaylist(specialPlaylists, playback, allows, canPlay)
    or firstActivePlaylist(activePlaydeck, playback, allows, canPlay)
end

---@param groupName string
---@param mcmPath string?
---@param originalTable table?
---@return UpdatingSettingTable
local function getUpdatingSettingsTable(groupName, mcmPath, originalTable)
  local settingTable = originalTable or {}

  local settingGroup
  if isOpenMW then
    settingGroup = storage.playerSection(groupName)
  else
    assert(mcmPath)
    settingGroup = require(mcmPath).get(groupName)
  end

  local updateSettings
  if isOpenMW then
    updateSettings = function(_, updated)
      if updated then
        settingTable[updated] = settingGroup:get(updated)
      else
        for key, value in pairs(settingGroup:asTable()) do
          rawset(settingTable, key, value)
        end
      end
    end
  else
    updateSettings = function(_, updated)
      if updated then
        settingTable[updated] = rawget(settingGroup, updated)
      else
        for key, value in pairs(settingGroup) do
          rawset(settingTable, key, value)
        end
      end
    end
  end

  updateSettings()

  local newIndexFunction
  local shadowTable = {}

  if originalTable then
    for k, v in next, originalTable do
      rawset(originalTable, k, nil)
      rawset(shadowTable, k, v)
    end
  end

  if isOpenMW then
    settingGroup:subscribe(async:callback(updateSettings))

    newIndexFunction = function(_, k, v)
      if rawget(settingGroup:asTable(), k) ~= nil then
        settingGroup:set(k, v)
      else
        rawset(shadowTable, k, v)
      end
    end
  else
    ---@diagnostic disable-next-line: undefined-field
    table.subscribe(settingGroup, updateSettings)

    newIndexFunction = function(_, k, v)
      if rawget(settingGroup, k) ~= nil then
        rawset(settingGroup, k, v)
      else
        rawset(shadowTable, k, v)
      end
    end
  end

  return setmetatable({}, {
    __index = function(_, k)
      local value = rawget(settingTable, k)
      if value ~= nil then return value end

      value = rawget(shadowTable, k)
      if value ~= nil then return value end
    end,
    __newindex = newIndexFunction,
  })
end

--- Takes a table as input and returns a read-only one.
--- Commits seppuku if the input is not a table, so do be careful
---@param inTable table
---@param copy boolean? Whether to copy the table or make the original read-only
---@param strict boolean? Whether to make the table throw when indexing keys that don't exist
---@param visited table<table, table>?
---@return ReadOnlyTable
local function makeReadOnly(inTable, copy, strict, visited)
  if type(inTable) ~= 'table' then
    error(StrFormat('makeReadOnly: expected table, got %s', type(inTable)), 2)
  end
  visited = visited or {}

  -- Return already processed result if seen
  if visited[inTable] then return visited[inTable] end

  local res
  if copy then
    res = {}
    visited[inTable] = res
    for k, v in pairs(inTable) do
      local newk = (type(k) == 'table') and makeReadOnly(k, copy, strict, visited) or k
      local newv = (type(v) == 'table') and makeReadOnly(v, copy, strict, visited) or v
      res[newk] = newv
    end
  else
    res = inTable
    visited[inTable] = res
    -- Process all values
    for _, v in pairs(inTable) do
      if type(v) == 'table' then
        makeReadOnly(v, copy, strict, visited) -- modifies in place
      end
    end

    -- Process all table keys (must be done after values to avoid iteration issues)
    local tableKeys = {}
    for k in pairs(inTable) do
      if type(k) == 'table' then tableKeys[#tableKeys + 1] = k end
    end

    for i = 1, #tableKeys do
      local tk = tableKeys[i]
      makeReadOnly(tk, copy, strict, visited)
    end
  end

  local currentMT = getmetatable(res)

  if currentMT == nil then
    local MT = strict and StrictReadOnlyMT or ReadOnlyMT
    return setmetatable(res, MT)
  end

  return res
end

local function OMWGetStoredTracksOrder()
  -- We need a writeable playlists table here.
  return playlistsSection:asTable()
end

local function OMWSetStoredTracksOrder(playlistId, playlistTracksOrder)
  playlistsSection:set(playlistId, playlistTracksOrder)
end

local function OMWGetTracksSignature(playlistId) return signatureSection:get(playlistId) end

local function OMWSetTracksSignature(playlistId, signature)
  signatureSection:set(playlistId, signature)
end

---@type S3maphoreHelperModule
local utilModule = {
  debugLog = debugLog,
  deepCopy = deepCopy,
  deepToString = deepToString,
  getActivePlaylistByPriority = getActivePlaylistByPriority,
  getAllPlaylistFiles = getAllPlaylistFiles,
  getPlaylistFilePaths = getPlaylistFilePaths,
  getStoredTracksOrder = isOpenMW and OMWGetStoredTracksOrder,
  getTracksSignature = isOpenMW and OMWGetTracksSignature,
  setTracksSignature = isOpenMW and OMWSetTracksSignature,
  getTracksFromDirectory = getTracksFromDirectory,
  getUpdatingSettingsTable = getUpdatingSettingsTable,
  initMissingPlaylistFields = initMissingPlaylistFields,
  initTracksOrder = initTracksOrder,
  isTrack = isTrack,
  makeTracksSignature = makeTracksSignature,
  makeReadOnly = makeReadOnly,
  setStoredTracksOrder = isOpenMW and OMWSetStoredTracksOrder,
  trackPath = trackPath,
}

return utilModule
