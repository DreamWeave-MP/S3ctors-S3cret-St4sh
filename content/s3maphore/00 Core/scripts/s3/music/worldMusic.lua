---@module 'doc.s3maphoreTypes'
---@omw-context player

---Which objects of the world play music themselves, for worldMusicians to play it from them, and the
---playlist that keeps the score quiet meanwhile. An object is one of these when
--- - there are songs in `music/world/<its ID>/`, or
--- - it is an activator whose ID starts with `s3m_speaker_`, and it is called what it plays: a
---   playlist, or a folder in `music/`.

local ambient = require 'openmw.ambient'
local core = require 'openmw.core'
local gameSelf = require 'openmw.self'
local types = require 'openmw.types'
local vfs = require 'openmw.vfs'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local LoadProblems = require 'scripts.s3.music.loadProblems'
local MusicManager = require 'scripts.s3.music.musicManager'
local Placements = require 'scripts.s3.music.placements'
local Player = require 'scripts.s3.music.player'
local PlaylistPriority = require 'doc.playlistPriority'
local PlaylistSets = require 'scripts.s3.music.playlistSets'
local PlaylistState = require 'scripts.s3.music.playlistState'
local Text = require 'scripts.s3.music.text'
local When = require 'scripts.s3.music.playlistConditions.when'
local musicUtil = require 'scripts.s3.music.util'

local StrFormat, StrGsub, StrLower, StrMatch, StrSub, TableSort, next =
  string.format, string.gsub, string.lower, string.match, string.sub, table.sort, next

local IsMusicPlaying = ambient.isMusicPlaying

local WorldFolder = 'music/world/'
local BaseSpeaker, SpeakerPrefix = 's3m_speaker', 's3m_speaker_'

-- Every kind of object that can stand in a cell.
local PlacedTypes = {
  'Activator',
  'NPC',
  'Creature',
  'Static',
  'Light',
  'Container',
  'Miscellaneous',
  'Door',
  'Book',
  'Weapon',
  'Armor',
  'Clothing',
  'Apparatus',
  'Ingredient',
  'Lockpick',
  'Potion',
  'Probe',
  'Repair',
}

---@type string[]
local None = {}

local WorldMusic = {}

---What each record plays, or nil when nothing does.
---@type table<string, S3maphoreWorldSourceChoice>?
local choices

-- What the global script was told last: the playlists as they were then, which of those that are played
-- were on, and whether the score was quiet.
---@type integer?
local revision
---@type table<string, boolean>
local wasOn = {}
local isListening = false

---@type table<string, true>
local failed = {}

---@param recordId string
---@return boolean
local function isPlaceable(recordId)
  for index = 1, #PlacedTypes do
    local kind = types[PlacedTypes[index]]
    if kind and kind.records[recordId] then return true end
  end
  return false
end

---The songs in each folder of `music/world/`, by the ID it is called after.
---@return table<string, string[]>
local function readWorldFolder()
  local songs, strays = {}, 0
  for path in vfs.pathsWithPrefix(WorldFolder) do
    local recordId = StrMatch(StrSub(path, #WorldFolder + 1), '^([^/]+)/')
    if not recordId then
      if musicUtil.isTrack(path) then strays = strays + 1 end
    else
      recordId = StrLower(recordId)
      songs[recordId] = songs[recordId] or {}
      if musicUtil.isTrack(path) then songs[recordId][#songs[recordId] + 1] = path end
    end
  end
  if strays > 0 then LoadProblems.add(WorldFolder, Text 'WorldMusicStray') end
  return songs
end

---The playlist of this name, whether it is the ID or what the window shows.
---@param name string In lower case.
---@return string?
local function playlistCalled(name)
  local titled
  local ids = Catalog.ids()
  for index = 1, #ids do
    local id = ids[index]
    if StrLower(id) == name then return id end
    if
      not titled and StrLower(MusicManager.playlistMetadata.getPlaylistDisplayName(id)) == name
    then
      titled = id
    end
  end
  return titled
end

---What a speaker plays by its name, or why it plays nothing.
---@param name string
---@return S3maphoreWorldSourceChoice?
---@return string? problem
local function choiceNamed(name)
  name = StrMatch(StrLower((StrGsub(name, '\\', '/'))), '^%s*(.-)[%s/]*$')
  if name == '' then return nil, Text 'WorldMusicNoName' end

  local playlistId = playlistCalled(name)
  if playlistId then
    -- One that the player made is only there once everything was loaded.
    local playlist = MusicManager.registeredPlaylists[playlistId]
    if playlist and #playlist.tracks == 0 then
      return nil, Text('WorldMusicNoSongs', { name = playlistId })
    end
    return { isSpeaker = true, playlistId = playlistId }
  end

  local folder = StrFormat('%s/', musicUtil.trackPath(name))
  local tracks = musicUtil.getTracksFromDirectory(folder)
  if #tracks > 0 then return { isSpeaker = true, tracks = tracks } end
  if vfs.pathsWithPrefix(folder)() then return nil, Text('WorldMusicNoSongs', { name = folder }) end
  return nil, Text('WorldMusicNoMatch', { name = name })
end

---@param songs table<string, string[]>
---@return table<string, S3maphoreWorldSourceChoice>
local function findSpeakers(songs)
  local found = {}
  local records = types.Activator.records
  for index = 1, #records do
    local record = records[index]
    local recordId = StrLower(record.id)
    if StrSub(recordId, 1, #SpeakerPrefix) == SpeakerPrefix and not songs[recordId] then
      local choice, problem = choiceNamed(record.name or '')
      if problem then LoadProblems.add(recordId, problem) end
      found[recordId] = choice
    elseif StrSub(recordId, 1, #BaseSpeaker) == BaseSpeaker and not songs[recordId] then
      -- The one to copy, given a name instead of a copy, or a copy whose ID is not quite right.
      if recordId ~= BaseSpeaker or choiceNamed(record.name or '') then
        LoadProblems.add(recordId, Text('WorldMusicWrongId', { prefix = SpeakerPrefix }))
      end
    end
  end
  return found
end

---@param songs table<string, string[]>
---@param found table<string, S3maphoreWorldSourceChoice>
---@return nil
local function addFolders(songs, found)
  local recordIds = {}
  for recordId in next, songs do
    recordIds[#recordIds + 1] = recordId
  end
  TableSort(recordIds)

  for index = 1, #recordIds do
    local recordId = recordIds[index]
    local folder = StrFormat('%s%s/', WorldFolder, recordId)
    if #songs[recordId] == 0 then
      LoadProblems.add(folder, Text('WorldMusicNoSongs', { name = folder }))
    elseif not isPlaceable(recordId) then
      LoadProblems.add(folder, Text('WorldMusicNoRecord', { id = recordId }))
    else
      found[recordId] = {
        isSpeaker = StrSub(recordId, 1, #SpeakerPrefix) == SpeakerPrefix,
        tracks = songs[recordId],
      }
    end
  end
end

---@param playlistId string
---@return boolean
local function isOn(playlistId)
  local playlist = MusicManager.registeredPlaylists[playlistId]
  return playlist ~= nil and playlist.active == true and PlaylistSets.allows(playlistId)
end

---Whether the global script knows the playlists as they are. Scripts switch them on and off without a
---new revision.
---@return boolean
local function isUpToDate()
  if revision ~= Catalog.revision() then return false end
  for playlistId, was in next, wasOn do
    if isOn(playlistId) ~= was then return false end
  end
  return true
end

---Tell the global script what plays what, with the playlists as they are now.
---@return nil
local function sendSources()
  ---@type table<string, S3maphoreWorldSource>
  local sources = {}
  for recordId, choice in
    next,
    choices --[[@as table<string, S3maphoreWorldSourceChoice>]]
  do
    local tracks, randomize = choice.tracks, true
    if choice.playlistId then
      local playlist, isPlayed =
        MusicManager.registeredPlaylists[choice.playlistId], isOn(choice.playlistId)
      wasOn[choice.playlistId] = isPlayed
      tracks = isPlayed and playlist.tracks or None
      randomize = isPlayed and playlist.randomize == true
    end
    sources[recordId] = {
      isSpeaker = choice.isSpeaker,
      randomize = randomize,
      tracks = tracks --[[@as string[] ]],
    }
  end
  core.sendGlobalEvent('S3maphoreWorldMusicSources', sources)
end

WorldMusic.name = WorldFolder

---The playlist that wins where an object plays, when there is one that does.
---@return S3maphoreSourcedPlaylist[]
function WorldMusic.playlists()
  local songs = readWorldFolder()
  local found = findSpeakers(songs)
  addFolders(songs, found)
  if next(found) == nil then return {} end

  choices = found
  for recordId in next, found do
    Placements.watch(recordId)
  end

  return {
    {
      origin = WorldFolder,
      owner = WorldFolder,
      playlist = {
        condition = When.nearWorldMusic(),
        id = 'Music in the World',
        interruptMode = MusicManager.INTERRUPT.Override,
        -- Before the music of any place, and after that of a battle.
        priority = PlaylistPriority.Marker - 40,
        silent = true,
      },
    },
  }
end

---Keep the global script up to date. Objects play only while a playlist keeps the score quiet, and
---nothing is left to hear of what played before, so that there are never two songs at once.
---@return nil
function WorldMusic.update()
  if not choices then return end

  if not isUpToDate() then
    revision = Catalog.revision()
    sendSources()
  end

  local isQuiet = Player.keptQuietBy() ~= nil and not IsMusicPlaying()
  if isQuiet == isListening then return end
  isListening = isQuiet
  core.sendGlobalEvent(
    'S3maphoreWorldMusicListener',
    { isListening = isQuiet, player = gameSelf.object }
  )
end

---@param isNear boolean Whether an object that plays music is in hearing range.
---@return nil
function WorldMusic.setNear(isNear)
  PlaylistState.nearWorldMusic = isNear
  gameSelf:sendEvent('S3maphoreStateChanged', MusicManager.STATE_FLAGS.WORLD_MUSIC)
end

---An object gave up, because none of its songs could be played.
---@param failure S3maphoreWorldMusicFailure
---@return boolean isNew
function WorldMusic.noteFailure(failure)
  if failed[failure.recordId] then return false end
  failed[failure.recordId] = true
  LoadProblems.add(failure.recordId, Text('WorldMusicUnplayable', { track = failure.track }))
  return true
end

return WorldMusic
