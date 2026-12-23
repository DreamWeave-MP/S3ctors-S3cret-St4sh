---@module 'doc.s3maphoreTypes'
---@omw-context player

local coCreate, coResume, coStatus, coYield, error, next, pcall, print, type, ToString =
  coroutine.create,
  coroutine.resume,
  coroutine.status,
  coroutine.yield,
  error,
  next,
  pcall,
  print,
  type,
  tostring

local StrFormat, StrGsub, StrLower, StrMatch =
  string.format, string.gsub, string.lower, string.match

local core = require 'openmw.core'
local util = require 'openmw.util'
local vfs = require 'openmw.vfs'

local musicUtil = require 'scripts.s3.music.util'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local LoadProblems = require 'scripts.s3.music.loadProblems'
local MusicManager = require 'scripts.s3.music.musicManager'
local MusicSpots = require 'scripts.s3.music.musicSpots'
local PlaylistSources = require 'scripts.s3.music.playlistSources'
local SharedDetails = require 'scripts.s3.music.sharedDetails'
local Text = require 'scripts.s3.music.text'

local GetRealTime = core.getRealTime

-- How long a frame may spend loading playlists, in seconds.
local FrameBudget = 0.002

--- Takes any number of paramaters and deep prints them, if debug logging is enabled
local function printOverride(...) musicUtil.debugLog(musicUtil.deepToString({ ... }, 3)) end

---@class S3maphorePlaylistEnv
local PlaylistEnvironment = {
  playSpecialTrack = MusicManager.playSpecialTrack,
  skipTrack = MusicManager.skipTrack,
  setPlaylistActive = MusicManager.setPlaylistActive,
  timeOfDay = MusicManager.playlistTimeOfDay,
  INTERRUPT = MusicManager.INTERRUPT,
  ---@type PlaylistPriority
  PlaylistPriority = require 'doc.playlistPriority',
  Tilesets = require 'doc.tilesets',
  When = require 'scripts.s3.music.playlistConditions.when',
  Playback = {
    rules = require('scripts.s3.music.playlistRules').rules,
    state = require 'scripts.s3.music.playlistState',
  },
  --- Don't interfaces HAVE to be tables?
  ---@type table <string, any>
  I = require 'openmw.interfaces',
  math = math,
  require = require,
  string = string,
  table = table,
  ipairs = ipairs,
  pairs = pairs,
  print = printOverride,
}

---@type S3maphoreLoadProgress
local LoadProgress = { currentFile = 'Playlists/ discovery', playlistCount = 0 }

---Stop reading a file, and say why.
---@param reason string
---@param failure? any
---@return nil
local function reject(reason, failure) error({ failure = failure, reason = reason }, 0) end

---@param reason string The message to use, which has another for when the line is known.
---@param failure any
---@return string
local function atLine(reason, failure)
  local line = LoadProblems.lineOf(failure)
  if not line then return Text(reason) end
  return Text(StrFormat('%sAtLine', reason), { line = line })
end

---@param file string
---@return S3maphorePlaylist[]
---@return string? details Names and credits, as a metadata file has them.
local function readPlaylists(file)
  local handle, openError = vfs.open(file)
  if not handle then reject(Text 'FileNotOpened', openError) end

  local code, readError = handle:read '*a'
  handle:close()
  if code == nil then reject(Text 'FileNotRead', readError) end

  local compiled, chunk = pcall(util.loadCode, code, PlaylistEnvironment)
  if not compiled then reject(atLine('FileMistake', chunk), chunk) end

  local ran, result = pcall(chunk)
  if not ran then reject(atLine('FileError', result), result) end
  if type(result) ~= 'table' then reject(Text 'FileNoList') end

  local count = #result
  for key in next, result do
    if type(key) ~= 'number' or key < 1 or key % 1 ~= 0 or key > count then
      reject(Text 'FileOddList', StrFormat('unexpected key %s', ToString(key)))
    end
  end
  return result, SharedDetails.find(code)
end

---A name for one playlist of a file, for a player to find it by.
---@param playlist any
---@param index integer
---@return string
local function nameOf(playlist, index)
  local id = type(playlist) == 'table' and playlist.id
  if type(id) == 'string' then return StrFormat('"%s"', id) end
  return Text('PlaylistNumber', { number = index })
end

---@param playlist S3maphorePlaylist
---@param owner string What edits of the playlist are saved under.
---@param origin string Where a problem with it is said to be.
---@param index integer
---@return nil
local function register(playlist, owner, origin, index)
  LoadProblems.using(origin)
  local ok, failure = pcall(Catalog.registerSource, playlist, owner)
  LoadProblems.using()
  if ok then
    musicUtil.debugLog('Registered playlist: %s', playlist.id)
    LoadProgress.playlistCount = LoadProgress.playlistCount + 1
    if playlist.spots ~= nil then
      local shared, problem = pcall(MusicSpots.share, playlist.spots)
      if not shared then LoadProblems.add(origin, Text 'SpotUnusable', problem) end
    end
  else
    LoadProblems.add(
      origin,
      Text('PlaylistUnusable', { playlist = nameOf(playlist, index) }),
      failure
    )
  end
end

---@param file string
---@return nil
local function loadPlaylistFile(file)
  musicUtil.debugLog('reading playlist file: %s', file)

  local read, result, details = pcall(readPlaylists, file)
  if not read then
    ---@type any
    local failure = result
    local rejected = type(failure) == 'table'
    LoadProblems.add(
      file,
      rejected and failure.reason or Text 'FileNotRead',
      rejected and failure.failure or not rejected and failure or nil
    )
    return
  end

  if details then
    local ok, failure = pcall(MusicManager.playlistMetadata.loadYamlFile, file, details)
    if not ok then LoadProblems.add(file, Text 'MetadataUnreadable', failure) end
  end

  local owner = StrLower((StrGsub(file, '\\', '/')))
  for index = 1, #result do
    register(result[index], owner, file, index)
    coYield()
  end
end

---@param source S3maphorePlaylistSource
---@return nil
local function loadPlaylistSource(source)
  local ok, entries = pcall(source.playlists)
  if not ok then return LoadProblems.add(source.name, Text 'FileNotRead', entries) end

  for index = 1, #entries do
    local entry = entries[index]
    LoadProgress.currentFile = entry.origin
    if not Catalog.source(entry.playlist.id) then
      register(entry.playlist, entry.owner, entry.origin, index)
    end
    coYield()
  end
end

---@return nil
local function playlistCoroutineLoader()
  local files = musicUtil.getAllPlaylistFiles()

  for fileIndex = 1, #files do
    local file = files[fileIndex]
    LoadProgress.currentFile = file

    if StrMatch(file, '%.ya?ml$') then
      local ok, failure = pcall(MusicManager.playlistMetadata.loadYamlFile, file)
      if not ok then LoadProblems.add(file, Text 'MetadataUnreadable', failure) end
      coYield()
    elseif StrMatch(file, '%.lua$') then
      loadPlaylistFile(file)
    end
  end

  local lastFile = LoadProgress.currentFile
  for index = 1, #PlaylistSources do
    loadPlaylistSource(PlaylistSources[index])
  end
  LoadProgress.currentFile = lastFile
end

-- Create the coroutine
local playlistLoaderCo = coCreate(playlistCoroutineLoader)

---@return S3maphorePlaylistEnv? PlaylistEnvironment once non-nil, loading has finished and playback can start
local function loadNext()
  if coStatus(playlistLoaderCo) == 'dead' then return end

  local ok, failure = coResume(playlistLoaderCo)
  if not ok then LoadProblems.add(LoadProgress.currentFile, Text 'LoadingStopped', failure) end

  if coStatus(playlistLoaderCo) == 'dead' then
    Catalog.finishLoading()
    print(
      StrFormat(
        '[ S3MAPHORE ]: %d playlists loaded. Ready to play music!',
        LoadProgress.playlistCount
      )
    )

    return PlaylistEnvironment
  end
end

---Load for as long as a frame can spare.
---@return S3maphorePlaylistEnv? PlaylistEnvironment once non-nil, loading has finished and playback can start
local function loadPlaylists()
  local deadline = GetRealTime() + FrameBudget
  repeat
    local environment = loadNext()
    if environment then return environment end
  until coStatus(playlistLoaderCo) == 'dead' or GetRealTime() >= deadline
end

return {
  loadPlaylists = loadPlaylists,
  progress = LoadProgress,
}
