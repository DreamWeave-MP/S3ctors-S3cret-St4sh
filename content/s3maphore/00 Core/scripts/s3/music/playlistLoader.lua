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

---@param reason string
---@param failure any
---@return string
local function atLine(reason, failure)
  local line = LoadProblems.lineOf(failure)
  return line and StrFormat('%s, near line %s.', reason, line) or StrFormat('%s.', reason)
end

---@param file string
---@return S3maphorePlaylist[]
local function readPlaylists(file)
  local handle, openError = vfs.open(file)
  if not handle then reject('It cannot be opened.', openError) end

  local code, readError = handle:read '*a'
  handle:close()
  if code == nil then reject('It cannot be read.', readError) end

  local compiled, chunk = pcall(util.loadCode, code, PlaylistEnvironment)
  if not compiled then reject(atLine('There is a mistake in how it is written', chunk), chunk) end

  local ran, result = pcall(chunk)
  if not ran then reject(atLine('It stopped with an error', result), result) end
  if type(result) ~= 'table' then reject 'It does not return a list of playlists.' end

  local count = #result
  for key in next, result do
    if type(key) ~= 'number' or key < 1 or key % 1 ~= 0 or key > count then
      reject(
        'It returns something other than a plain list of playlists.',
        StrFormat('unexpected key %s', ToString(key))
      )
    end
  end
  return result
end

---A name for one playlist of a file, for a player to find it by.
---@param playlist any
---@param index integer
---@return string
local function nameOf(playlist, index)
  local id = type(playlist) == 'table' and playlist.id
  if type(id) == 'string' then return StrFormat('"%s"', id) end
  return StrFormat('number %d', index)
end

---@param file string
---@return nil
local function loadPlaylistFile(file)
  musicUtil.debugLog('reading playlist file: %s', file)

  local read, result = pcall(readPlaylists, file)
  if not read then
    local rejected = type(result) == 'table'
    LoadProblems.add(
      file,
      rejected and result.reason or 'It cannot be read.',
      rejected and result.failure or not rejected and result or nil
    )
    return
  end

  local owner = StrLower((StrGsub(file, '\\', '/')))
  for index = 1, #result do
    local playlist = result[index]
    local ok, failure = pcall(Catalog.registerSource, playlist, owner)
    if ok then
      musicUtil.debugLog('Registered playlist: %s', playlist.id)
      LoadProgress.playlistCount = LoadProgress.playlistCount + 1
    else
      LoadProblems.add(
        file,
        StrFormat('Its playlist %s cannot be used.', nameOf(playlist, index)),
        failure
      )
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
      if not ok then
        LoadProblems.add(file, 'The names and descriptions in it cannot be read.', failure)
      end
      coYield()
    elseif StrMatch(file, '%.lua$') then
      loadPlaylistFile(file)
    end
  end
end

-- Create the coroutine
local playlistLoaderCo = coCreate(playlistCoroutineLoader)

---@return S3maphorePlaylistEnv? PlaylistEnvironment once non-nil, loading has finished and playback can start
local function loadNext()
  if coStatus(playlistLoaderCo) == 'dead' then return end

  local ok, failure = coResume(playlistLoaderCo)
  if not ok then
    LoadProblems.add(
      LoadProgress.currentFile,
      'S3maphore stopped here, and read no more playlist files.',
      failure
    )
  end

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
