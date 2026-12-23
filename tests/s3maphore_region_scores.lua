---@omw-context none

---The playlists that regions and places get from a music folder or a sound record named after them,
---and what is said about a name that is wrong.

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_region_scores%.lua$' or '.'
package.path = table.concat({
  root .. '/content/h3lp_yours3lf/?.lua',
  root .. '/content/s3maphore/00 Core/?.lua',
  root .. '/content/s3maphore/00 Core/?/init.lua',
  root .. '/tests/?.lua',
  package.path,
}, ';')

local StrFormat = string.format

local L10n = require('support.l10n').l10n
local Core = require 'support.s3maphoreCore'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local PlaylistPriority = require 'doc.playlistPriority'
local When = require 'scripts.s3.music.playlistConditions.when'

local Regions = {
  { id = 'bitter coast region', name = 'Bitter Coast Region' },
  { id = 'west gash region', name = 'West Gash Region' },
  { id = 'azura\'s coast region', name = 'Azura\'s Coast Region' },
  { id = 'tr_reg_41', name = 'Old Ebonheart Fields' },
}

---A list that also finds its records by ID, as those of the game do.
---@param records table[]
---@return table
local function store(records)
  local result = {}
  for index = 1, #records do
    result[index], result[records[index].id] = records[index], records[index]
  end
  return result
end

---@param sounds table<string, table[]> The sound list of a region, by its ID.
---@return table
local function regionsWith(sounds)
  local result = {}
  for index = 1, #Regions do
    local region = Regions[index]
    result[index] = { id = region.id, name = region.name, sounds = sounds[region.id] or {} }
  end
  return store(result)
end

---@param id string
---@param chance? integer
---@return { soundId: string, chance: integer }
local function sound(id, chance) return { chance = chance or 0, soundId = id } end

---@class RegionScoresTest
---@field files string[]
---@field sounds? table<string, table[]>
---@field records? { id: string, fileName: string }[]
---@field playlists? S3maphorePlaylist[] What playlist files made.
---@field edited? string A playlist that only has saved edits.

---Ask a source for its playlists.
---@param module string
---@param test RegionScoresTest
---@return table<string, S3maphoreSourcedPlaylist> byId
---@return S3maphoreLoadProblem[] problems
---@return table[] events
---@return integer count
local function ask(module, test)
  for name in next, package.loaded do
    if name:find '^scripts%.' or name:find '^openmw' then package.loaded[name] = nil end
  end

  local ofFiles, ids, problems, events = {}, {}, {}, {}
  for index = 1, #(test.playlists or {}) do
    local playlist = test.playlists[index]
    ids[index], ofFiles[playlist.id] = playlist.id, { playlist = playlist }
  end
  ids[#ids + 1] = test.edited

  package.loaded['openmw.core'] = {
    l10n = L10n,
    regions = { records = regionsWith(test.sounds or {}) },
    sendGlobalEvent = function(name, data) events[#events + 1] = { data = data, name = name } end,
    sound = { records = store(test.records or {}) },
  }
  package.loaded['openmw.self'] = { object = 'the player' }
  package.loaded['scripts.s3.music.loadProblems'] = {
    add = function(file, reason) problems[#problems + 1] = { file = file, reason = reason } end,
  }
  package.loaded['scripts.s3.music.playlistCatalog'] = {
    ids = function() return ids end,
    source = function(id) return ofFiles[id] end,
  }
  package.loaded['scripts.s3.music.util'] = {
    getTracksFromDirectory = function(prefix)
      local result = {}
      for index = 1, #test.files do
        local file = StrFormat('music/%s', test.files[index])
        if file:sub(1, #prefix) == prefix then result[#result + 1] = file end
      end
      return result
    end,
    isTrack = function(path) return path:find '%.wav$' ~= nil end,
  }

  local byId, list = {}, require(module).playlists()
  for index = 1, #list do
    local id = list[index].playlist.id
    assert(not byId[id], StrFormat('two playlists called %s', id))
    byId[id] = list[index]
  end
  return byId, problems, events, #list
end

---@param test RegionScoresTest
local function regions(test) return ask('scripts.s3.music.regionScores', test) end

---@param test RegionScoresTest
local function cells(test) return ask('scripts.s3.music.cellScores', test) end

---@param entry S3maphoreSourcedPlaylist?
---@param priority number
---@param tracks string
---@param condition S3maphoreConditionNode
---@return nil
local function check(entry, priority, tracks, condition)
  assert(entry, 'the playlist is missing')
  local playlist = entry.playlist
  assert(playlist.priority == priority, StrFormat('%s: %s', playlist.id, playlist.priority))
  local found = table.concat(playlist.tracks, ' ')
  assert(found == tracks, StrFormat('%s: %s', playlist.id, found))
  assert(PlaylistConditions.equals(playlist.condition, condition), playlist.id)
end

---@param problems S3maphoreLoadProblem[]
---@param expected string[][] The file and a part of the reason of each.
---@return nil
local function checkProblems(problems, expected)
  for index = 1, #problems do
    local problem, wanted = problems[index], expected[index]
    local said = StrFormat('%s: %s', problem.file, problem.reason)
    assert(wanted, StrFormat('unexpected: %s', said))
    assert(problem.file == wanted[1], said)
    assert(problem.reason:find(wanted[2], 1, true), said)
  end
  assert(#problems == #expected, StrFormat('%d of %d problems', #problems, #expected))
end

local Region = PlaylistPriority.Region - 10
local WestGash = When.region { 'west gash region' }

-- Nothing is made and nothing is said without a score.
do
  local _, problems, events, count = regions {
    files = { 'explore/a.mp3' },
    records = { { id = 's3m_score_template', fileName = 'sound/' }, { id = 'wind', fileName = '' } },
    sounds = { ['west gash region'] = { sound('wind', 20) } },
  }
  assert(count == 0 and #events == 0)
  checkProblems(problems, {})
end

-- One sound in two regions is one playlist, with its night and its battles.
do
  local found, problems, _, count = regions {
    files = {
      'westgash/a.mp3',
      'westgash/night/b.mp3',
      'westgash/combat/c.mp3',
      'westgashes/no.mp3',
    },
    records = { { id = 's3m_score_westgash', fileName = 'sound/' } },
    sounds = {
      ['bitter coast region'] = { sound 's3m_score_westgash' },
      ['west gash region'] = { sound('wind', 20), sound 's3m_score_westgash' },
    },
  }
  local both = When.region { 'bitter coast region', 'west gash region' }
  assert(count == 3)
  check(found['Score/westgash'], Region, 'music/westgash/a.mp3', both)
  check(
    found['Score/westgash/night'],
    Region - 1,
    'music/westgash/night/b.mp3',
    When.all { both, When.timeOfDay(20, 6) }
  )
  check(found['Score/westgash/combat'], 199, 'music/westgash/combat/c.mp3', both)
  assert(found['Score/westgash'].origin == 's3m_score_westgash')
  checkProblems(problems, {})
end

-- Two sounds for one folder are one score, even in regions of their own.
do
  local found, problems, _, count = regions {
    files = { 'the west/a.mp3' },
    records = {
      { id = 's3m_score_the_west', fileName = 'sound/' },
      { id = 's3m_score_west', fileName = 'sound/the west' },
    },
    sounds = {
      ['bitter coast region'] = { sound 's3m_score_the_west' },
      ['west gash region'] = { sound 's3m_score_west' },
    },
  }
  assert(count == 1)
  check(
    found['Score/the west'],
    Region,
    'music/the west/a.mp3',
    When.region { 'bitter coast region', 'west gash region' }
  )
  checkProblems(problems, {})
end

-- The scores of one region play together, each song once, whatever else one of them is used for.
do
  local found, problems, _, count = regions {
    files = { 'a/1.mp3', 'a/night/2.mp3', 'b/3.mp3', 'regions/west_gash/4.mp3' },
    records = {
      { id = 's3m_score_a', fileName = 'sound/' },
      { id = 's3m_score_b', fileName = 'sound/' },
      { id = 's3m_score_c', fileName = 'sound/music/a' },
    },
    sounds = {
      ['bitter coast region'] = { sound 's3m_score_b' },
      ['west gash region'] = {
        sound 's3m_score_b',
        sound 's3m_score_a',
        sound 's3m_score_a',
        sound 's3m_score_c',
      },
    },
  }
  assert(count == 3)
  check(found['Score/b'], Region, 'music/b/3.mp3', When.region { 'bitter coast region' })
  check(
    found['Region/west_gash + Score/a + Score/b'],
    Region,
    'music/regions/west_gash/4.mp3 music/a/1.mp3 music/b/3.mp3',
    WestGash
  )
  check(
    found['Region/west_gash + Score/a + Score/b/night'],
    Region - 1,
    'music/a/night/2.mp3',
    When.all { WestGash, When.timeOfDay(20, 6) }
  )
  checkProblems(problems, {})
end

-- A name with spaces, underscores for them, a sound file that says it, and a real sound file.
for _, record in
  next,
  {
    { id = 's3m_score_my west gash', fileName = 'sound/' },
    { id = 's3m_score_my_west_gash', fileName = 'sound/' },
    { id = 's3m_score_wg', fileName = 'sound/My West Gash/' },
    { id = 's3m_score_wg', fileName = 'sound/music\\my west gash' },
    { id = 's3m_score_my_west_gash', fileName = 'sound/fx/envrn/wind.wav' },
  }
do
  local _, problems, _, count = regions {
    files = { 'my west gash/a.mp3' },
    records = { record },
    sounds = { ['west gash region'] = { sound(record.id) } },
  }
  assert(count == 1, record.id)
  checkProblems(problems, {})
end

-- The songs of a playlist that is not a folder.
do
  local songs = { 'music/one/a.mp3', 'music/two/b.mp3' }
  local found, problems = regions {
    files = {},
    playlists = { { id = 'My Mod/Moors', priority = 900, tracks = songs } },
    records = { { id = 's3m_score_my mod/moors', fileName = 'sound/' } },
    sounds = { ['west gash region'] = { sound 's3m_score_my mod/moors' } },
  }
  local score = found['Score/My Mod/Moors']
  check(score, Region, 'music/one/a.mp3 music/two/b.mp3', WestGash)
  assert(score.playlist.tracks ~= songs, 'the songs are still the other playlist\'s')
  checkProblems(problems, {})
end

-- One score is the night folder of another, or a playlist of that name.
do
  local found, problems, _, count = regions {
    files = { 'moors/a.mp3', 'moors/night/b.mp3' },
    playlists = { { id = 'Moors/Day', priority = 900, tracks = { 'music/c.mp3' } } },
    records = {
      { id = 's3m_score_moors', fileName = 'sound/' },
      { id = 's3m_score_moors/night', fileName = 'sound/' },
      { id = 's3m_score_moors/day', fileName = 'sound/' },
    },
    sounds = {
      ['azura\'s coast region'] = { sound 's3m_score_moors/day' },
      ['bitter coast region'] = { sound 's3m_score_moors' },
      ['west gash region'] = { sound 's3m_score_moors/night' },
    },
  }
  local coast = When.region { 'bitter coast region' }
  assert(count == 4)
  check(found['Score/moors'], Region, 'music/moors/a.mp3', coast)
  check(
    found['Score/moors/night'],
    Region - 1,
    'music/moors/night/b.mp3',
    When.all { coast, When.timeOfDay(20, 6) }
  )
  check(found['Score/moors/night (all)'], Region, 'music/moors/night/b.mp3', WestGash)
  check(
    found['Score/Moors/Day (all)'],
    Region,
    'music/c.mp3',
    When.region { 'azura\'s coast region' }
  )
  checkProblems(problems, {})
end

-- What an author gets wrong in a sound record, or in a region.
do
  local _, problems, _, count = regions {
    files = { 'westgash/a.mp3', 'regions/west gash/b.mp3' },
    playlists = { { id = 'Moors', priority = 900, tracks = { 'music/westgash/a.mp3' } } },
    records = {
      { id = 's3m_score_westgesh', fileName = 'sound/' },
      { id = 's3m_score_nothing like it', fileName = 'sound/' },
      { id = 's3m_score_', fileName = 'sound/' },
      { id = 's3m_score_regions', fileName = 'sound/' },
      { id = 's3m_score_westgash', fileName = 'sound/' },
      { id = 's3m_score_unused', fileName = 'sound/' },
    },
    sounds = {
      ['bitter coast region'] = {
        sound 's3m_score_westgesh',
        sound 's3m_score_nothing like it',
        sound 's3m_score_',
        sound 's3m_score_regions',
        sound 's3m_score_mors',
        sound('s3m_score_westgash', 30),
      },
    },
  }
  assert(count == 2, 'what is right still plays')
  checkProblems(problems, {
    { 's3m_score_westgesh', '"westgash"' },
    { 's3m_score_nothing like it', 'no songs in music/nothing like it/' },
    { 's3m_score_', 'end with the name' },
    { 's3m_score_regions', 'music/regions/' },
    { 's3m_score_mors', '"Moors"' },
    { 's3m_score_westgash', 'Bitter Coast Region has to be 0, not 30' },
    { 's3m_score_unused', 'no region' },
  })
end

-- A folder is found by the region's ID or name, with or without the word "region".
for folder, region in
  next,
  {
    ['azuras coast'] = 'azura\'s coast region',
    ['azura\'s_coast_region'] = 'azura\'s coast region',
    ['tr_reg_41'] = 'tr_reg_41',
    ['old ebonheart fields'] = 'tr_reg_41',
  }
do
  local found, problems, _, count = regions {
    files = {
      StrFormat('regions/%s/a.mp3', folder),
      StrFormat('regions/%s/day/b.mp3', folder),
    },
  }
  assert(count == 2, folder)
  checkProblems(problems, {})
  for _, entry in next, found do
    if not entry.playlist.id:find '/day$' then
      check(entry, Region, StrFormat('music/regions/%s/a.mp3', folder), When.region { region })
      assert(entry.playlist.id == StrFormat('Region/%s', folder), entry.playlist.id)
      assert(entry.origin == StrFormat('music/regions/%s/', folder))
    end
  end
end

-- Folders for no region, and songs in no folder.
do
  local _, problems, _, count = regions {
    files = {
      'regions/loose.mp3',
      'regions/west gsah/a.mp3',
      'regions/gash/a.mp3',
      'regions/tamriel/a.mp3',
      'regions/tamriel/night/b.mp3',
    },
  }
  assert(count == 0)
  checkProblems(problems, {
    { 'music/regions/', 'named after a place' },
    { 'music/regions/west gsah/', '"West Gash Region"' },
    { 'music/regions/gash/', '"West Gash Region"' },
    { 'music/regions/tamriel/', 'no region called "tamriel".' },
  })
end

-- Folders that a playlist file already plays are its own, whatever they are called.
do
  local _, problems, _, count = regions {
    files = { 'regions/desert/a.mp3', 'regions/west gash/b.mp3' },
    playlists = {
      { id = 'Regions/desert', priority = 900, tracks = { 'music/regions/desert/a.mp3' } },
      { id = 'regions/west gash/x', priority = 900, tracks = { 'music/regions/west gash/b.mp3' } },
    },
  }
  assert(count == 0)
  checkProblems(problems, {})

  _, problems, _, count = regions {
    files = { 'regions/loose.mp3', 'regions/desert/a.mp3', 'regions/west gash/b.mp3' },
    playlists = { { id = 'regions', priority = 900, tracks = { 'music/regions/loose.mp3' } } },
  }
  assert(count == 1, 'a region keeps its folder')
  checkProblems(problems, {})

  _, problems, _, count = regions {
    edited = 'regions/west gash',
    files = { 'regions/west gash/b.mp3' },
  }
  assert(count == 1, 'edits of a playlist whose file is gone take no folder')
  checkProblems(problems, {})
end

-- An OpenMW that does not tell player scripts about regions.
do
  regions { files = {} }
  package.loaded['openmw.core'].regions = nil
  assert(#require('scripts.s3.music.regionScores').playlists() == 0)
end

-- The folder of a place, which only the global script can say is one.
do
  local found, problems, events, count = cells {
    files = {
      'cells/balmora, guild of mages/a.mp3',
      'cells/balmora, guild of mages/combat/b.mp3',
      'cells/balmoar/c.mp3',
    },
  }
  local guild = When.cellNameExact { 'balmora, guild of mages' }
  assert(count == 3)
  check(
    found['Cell/balmora, guild of mages'],
    PlaylistPriority.CellExact - 1,
    'music/cells/balmora, guild of mages/a.mp3',
    guild
  )
  local battle = found['Cell/balmora, guild of mages/combat']
  check(battle, 160, 'music/cells/balmora, guild of mages/combat/b.mp3', guild)
  checkProblems(problems, {})
  assert(#events == 1 and events[1].name == 'S3maphoreFindCells')

  local request, answer = events[1].data, nil
  request.player = { sendEvent = function(_, name, data) answer = { data = data, name = name } end }
  package.loaded['openmw.world'] = {
    getCellByName = function(name)
      if name == 'balmora, guild of mages' then return { name = 'Balmora, Guild of Mages' } end
      -- The game finds the wilderness of a region this way.
      if name == 'west gash region' then return { name = '' } end
      error(StrFormat('Can\'t find cell with name %s', name))
    end,
  }
  local CellNames = require 'scripts.s3.music.cellNames'
  CellNames.find(request)
  assert(answer and answer.name == 'S3maphoreCellsNotFound')
  require('scripts.s3.music.cellScores').onNotFound(answer.data)
  checkProblems(problems, { { 'music/cells/balmoar/', '"balmoar"' } })

  answer = nil
  CellNames.find { names = { 'balmora, guild of mages' }, player = request.player }
  assert(answer == nil, 'nothing is wrong')
  CellNames.find { names = { 'west gash region' }, player = request.player }
  assert(answer, 'a region is no place')
end

-- No question for the global script when there is no folder.
do
  local _, _, events, count = cells { files = { 'explore/a.mp3' } }
  assert(count == 0 and #events == 0)
end

---The whole player script, in a region with a folder of its own and a playlist file for it.
---@return nil
local function testInGame()
  local Tracks = {
    'music/regions/west gash/mine.mp3',
    'music/regions/nowhere at all/lost.mp3',
    'music/cells/nowhere/lost.mp3',
  }
  local Files = { 'playlists/pack.lua' }
  local Playlist = [[return { {
    id = 'pack',
    priority = PlaylistPriority.Region - 1,
    tracks = { 'music/pack.mp3' },
    condition = When.region { 'west gash region' },
  } }]]

  local events = {}
  local options = {
    modules = {
      ['openmw.vfs'] = {
        fileExists = function() return true end,
        open = function()
          return { close = function() end, read = function() return Playlist end }
        end,
        pathsWithPrefix = function(prefix)
          local list, index = prefix == 'playlists/' and Files or Tracks, 0
          return function()
            repeat
              index = index + 1
            until not list[index] or list[index]:sub(1, #prefix) == prefix
            return list[index]
          end
        end,
      },
      ['scripts.s3.music.playlistRules'] = {
        clearCellCache = function() end,
        clearGlobalCombatTargetCache = function() end,
        clearJournalCache = function() end,
        rules = {
          cellNameExact = function() return false end,
          region = function(names) return names['west gash region'] or false end,
        },
      },
    },
    plays = true,
  }
  local game = Core.boot(options)
  local core = package.loaded['openmw.core']
  core.regions, core.sound = { records = regionsWith {} }, { records = store {} }
  game.start()

  assert(game.logged 'music/regions/nowhere at all/' == 1, 'a folder for no region is reported')
  assert(game.music.played[1] == Tracks[1], 'the folder plays instead of the pack')

  events[1] = #game.messages
  game.script.eventHandlers.S3maphoreCellsNotFound { 'nowhere' }
  assert(#game.messages == events[1] + 1, 'a late problem is still announced')
end

testInGame()

print 'S3maphore region score tests passed'
