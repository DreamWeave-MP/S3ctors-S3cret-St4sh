---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlists of regions. A region has a score when its sound list has a sound whose ID starts with
---s3m_score_, which names a music folder or a playlist, or when music/regions/ has a folder of its
---name. The songs of all scores of a region play together.

local core = require 'openmw.core'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local FolderPlaylists = require 'scripts.s3.music.folderPlaylists'
local LoadProblems = require 'scripts.s3.music.loadProblems'
local NameMatch = require 'scripts.s3.music.nameMatch'
local NamedFolders = require 'scripts.s3.music.namedFolders'
local PlaylistPriority = require 'doc.playlistPriority'
local Text = require 'scripts.s3.music.text'
local When = require 'scripts.s3.music.playlistConditions.when'
local musicUtil = require 'scripts.s3.music.util'

local StrFind, StrFormat, StrGsub, StrLower, StrMatch, StrSub, TableConcat, TableSort, next =
  string.find,
  string.format,
  string.gsub,
  string.lower,
  string.match,
  string.sub,
  table.concat,
  table.sort,
  next

local fold, nearest = NameMatch.fold, NameMatch.nearest

local SoundPrefix = 's3m_score_'
-- It ships with S3maphore to be copied, and is in no region.
local TemplateSound = 's3m_score_template'

local Parent = 'regions'
local Owner = 'music/regions/'

-- A region has a score because somebody gave it one, so it comes before the region playlists of files.
-- Some of those are a little above the others.
local Priority = PlaylistPriority.Region - 10
local BattlePriority = PlaylistPriority.BattleVanilla - 1

---@param region openmw.core.RegionRecord
---@return string
local function labelOf(region) return region.name ~= '' and region.name or region.id end

---@type table<string, true>
local LayerNames = { combat = true }
for index = 1, #FolderPlaylists.TimeLayers do
  LayerNames[FolderPlaylists.TimeLayers[index].name] = true
end

---What the playlist of a score is called. The night folder of a score already has a playlist called
---after both, so one that is a score by itself needs another name.
---@param kind 'Region'|'Score'
---@param path string
---@return string
local function scoreName(kind, path)
  local last = StrMatch(StrLower(path), '/([^/]+)$')
  return StrFormat(last and LayerNames[last] and '%s/%s (all)' or '%s/%s', kind, path)
end

---@param folder string
---@param origin string
---@return S3maphoreScore
local function folderScore(folder, origin)
  local below = StrSub(folder, 1, #Parent + 1) == StrFormat('%s/', Parent)
  return {
    folder = folder,
    name = below and scoreName('Region', StrSub(folder, #Parent + 2)) or scoreName('Score', folder),
    origin = origin,
  }
end

---Every music folder by its folded name, and every playlist from a file.
---@return S3maphoreMusicNames
local function allMusic()
  local folders, playlists = {}, {}

  local tracks = musicUtil.getTracksFromDirectory 'music/'
  for index = 1, #tracks do
    local slash = StrFind(tracks[index], '/', #'music/' + 1, true)
    while slash do
      local folder = StrSub(tracks[index], #'music/' + 1, slash - 1)
      folders[fold(folder)] = folder
      slash = StrFind(tracks[index], '/', slash + 1, true)
    end
  end

  local ids = Catalog.ids()
  for index = 1, #ids do
    local source = Catalog.source(ids[index])
    if source and next(source.playlist.tracks) then
      playlists[fold(ids[index])] = source.playlist
    end
  end
  return { folders = folders, playlists = playlists }
end

---What a score sound names. Its sound file goes before its ID, unless it is a real sound.
---@param soundId string
---@return string
local function nameOf(soundId)
  local record = core.sound.records[soundId]
  local file = record and record.fileName or ''
  file = StrGsub(StrGsub(StrLower(file), '\\', '/'), '^sound/', '')
  file = StrGsub(StrGsub(file, '^music/', ''), '/+$', '')
  if file ~= '' and not musicUtil.isTrack(file) then return file end
  return (StrGsub(StrSub(soundId, #SoundPrefix + 1), '^%s*(.-)%s*$', '%1'))
end

---@param soundId string
---@param name string
---@param music fun(): S3maphoreMusicNames
---@return S3maphoreScore? score Nil when there is no music for it, which is reported.
local function findMusic(soundId, name, music)
  if name == '' then return LoadProblems.add(soundId, Text 'ScoreNameless') end
  if name == Parent or name == 'cells' then
    return LoadProblems.add(soundId, Text('ScoreReserved', { folder = name }))
  end

  if next(musicUtil.getTracksFromDirectory(StrFormat('music/%s/', name))) then
    return folderScore(name, soundId)
  end

  local folders, playlists = music().folders, music().playlists
  local folder, playlist = folders[fold(name)], playlists[fold(name)]
  if folder then return folderScore(folder, soundId) end
  if playlist then
    return {
      name = scoreName('Score', playlist.id),
      origin = soundId,
      tracks = playlist.tracks,
    }
  end

  local names = {}
  for _, known in next, folders do
    names[#names + 1] = known
  end
  for _, known in next, playlists do
    names[#names + 1] = known.id
  end
  TableSort(names)

  local meant = nearest(name, names)
  LoadProblems.add(
    soundId,
    meant and Text('ScoreNoMusicNearest', { folder = name, nearest = meant })
      or Text('ScoreNoMusic', { folder = name })
  )
end

---@param regions openmw.core.RegionRecord[]
---@param add fun(regionId: string, score: S3maphoreScore)
---@return nil
local function addSounds(regions, add)
  ---@type table<string, S3maphoreScore|false>
  local scores = {}

  -- Going through all music is only needed for a name that is not exactly that of a folder.
  ---@type S3maphoreMusicNames?
  local known
  ---@return S3maphoreMusicNames
  local function music()
    known = known or allMusic()
    return known
  end

  for regionIndex = 1, #regions do
    local region = regions[regionIndex]
    local sounds = region.sounds
    for index = 1, #sounds do
      local soundId, chance = StrLower(sounds[index].soundId), sounds[index].chance

      if StrSub(soundId, 1, #SoundPrefix) == SoundPrefix then
        local score = scores[soundId]
        if score == nil then
          score = findMusic(soundId, nameOf(soundId), music) or false
          scores[soundId] = score
        end
        if score then add(region.id, score) end

        if chance > 0 then
          LoadProblems.add(
            soundId,
            Text('ScoreChance', { chance = chance, region = labelOf(region) })
          )
        end
      end
    end
  end

  local records = core.sound.records
  for index = 1, #records do
    local soundId = StrLower(records[index].id)
    if
      StrSub(soundId, 1, #SoundPrefix) == SoundPrefix
      and scores[soundId] == nil
      and soundId ~= TemplateSound
    then
      LoadProblems.add(soundId, Text 'ScoreUnused')
    end
  end
end

---A region's name as a folder may have it, which can do without the word every region ends with.
---@param name string
---@return string
local function regionKey(name) return (StrGsub(fold(name), ' region$', '')) end

---Every region by what a folder for it may be called.
---@param regions openmw.core.RegionRecord[]
---@return table<string, openmw.core.RegionRecord[]>
local function regionsByKey(regions)
  local byKey = {}

  ---@param key string
  ---@param region openmw.core.RegionRecord
  ---@return nil
  local function add(key, region)
    byKey[key] = byKey[key] or {}
    byKey[key][#byKey[key] + 1] = region
  end

  for index = 1, #regions do
    local region = regions[index]
    local idKey, nameKey = regionKey(region.id), regionKey(region.name)
    add(idKey, region)
    if nameKey ~= idKey and nameKey ~= '' then add(nameKey, region) end
  end
  return byKey
end

---@param regions openmw.core.RegionRecord[]
---@param add fun(regionId: string, score: S3maphoreScore)
---@return nil
local function addFolders(regions, add)
  local folders, isShared = NamedFolders.of(Parent)
  if #folders == 0 then return end

  local byKey, keys = regionsByKey(regions), {}
  for key in next, byKey do
    keys[#keys + 1] = key
  end
  TableSort(keys)

  for index = 1, #folders do
    local folder = folders[index]
    local key, origin = regionKey(folder), StrFormat('%s%s/', Owner, folder)
    local matches = byKey[key]

    if matches then
      local score = folderScore(StrFormat('%s/%s', Parent, folder), origin)
      for match = 1, #matches do
        add(matches[match].id, score)
      end
    elseif not isShared then
      local meant = nearest(key, keys)
      LoadProblems.add(
        origin,
        meant
            and Text('RegionUnknownNearest', { name = folder, nearest = labelOf(byKey[meant][1]) })
          or Text('RegionUnknown', { name = folder })
      )
    end
  end
end

---@param left S3maphoreScore
---@param right S3maphoreScore
---@return boolean
local function byName(left, right) return left.name < right.name end

---Put together the regions that have the same scores.
---@param byRegion table<string, S3maphoreScore[]>
---@return S3maphoreScoreGroup[]
local function groupRegions(byRegion)
  local regionIds, groups, byScores = {}, {}, {}
  for regionId in next, byRegion do
    regionIds[#regionIds + 1] = regionId
  end
  TableSort(regionIds)

  for index = 1, #regionIds do
    local scores, names, origins = byRegion[regionIds[index]], {}, {}
    TableSort(scores, byName)
    for score = 1, #scores do
      names[score], origins[score] = scores[score].name, scores[score].origin
    end

    local id = TableConcat(names, ' + ')
    local group = byScores[id]
    if not group then
      group = { id = id, origin = TableConcat(origins, ' + '), regionIds = {}, scores = scores }
      byScores[id], groups[#groups + 1] = group, group
    end
    group.regionIds[#group.regionIds + 1] = regionIds[index]
  end
  return groups
end

---@param group S3maphoreScoreGroup
---@return S3maphorePlaylist[]
local function playlistsOf(group)
  local condition = When.region(group.regionIds)
  local result = {}
  ---@type table<string, { seen: table<string, true>, tracks: string[] }>
  local byId = {}

  ---@param playlist S3maphorePlaylist
  ---@return nil
  local function merge(playlist)
    local tracks, merged = playlist.tracks or {}, byId[playlist.id]
    if not merged then
      merged = { seen = {}, tracks = {} }
      playlist.tracks = merged.tracks
      byId[playlist.id], result[#result + 1] = merged, playlist
    end

    for index = 1, #tracks do
      local track = tracks[index]
      if not merged.seen[track] then
        merged.seen[track] = true
        merged.tracks[#merged.tracks + 1] = track
      end
    end
  end

  for index = 1, #group.scores do
    local score = group.scores[index]
    if score.folder then
      local playlists = FolderPlaylists.build {
        battlePriority = BattlePriority,
        condition = condition,
        folder = score.folder,
        id = group.id,
        priority = Priority,
      }
      for playlist = 1, #playlists do
        merge(playlists[playlist])
      end
    else
      merge {
        condition = condition,
        id = group.id,
        priority = Priority,
        randomize = true,
        tracks = score.tracks,
      }
    end
  end
  return result
end

---@return S3maphoreSourcedPlaylist[]
local function playlists()
  local regions = core.regions and core.regions.records
  if not regions then return {} end

  ---@type table<string, S3maphoreScore[]>
  local byRegion = {}

  ---@param regionId string
  ---@param score S3maphoreScore
  ---@return nil
  local function add(regionId, score)
    local scores = byRegion[regionId] or {}
    byRegion[regionId] = scores
    for index = 1, #scores do
      if scores[index].name == score.name then return end
    end
    scores[#scores + 1] = score
  end

  addSounds(regions, add)
  addFolders(regions, add)

  local result, groups = {}, groupRegions(byRegion)
  for index = 1, #groups do
    local ofGroup = playlistsOf(groups[index])
    for playlist = 1, #ofGroup do
      result[#result + 1] =
        { origin = groups[index].origin, owner = Owner, playlist = ofGroup[playlist] }
    end
  end
  return result
end

---@type S3maphorePlaylistSource
return { name = Owner, playlists = playlists }
