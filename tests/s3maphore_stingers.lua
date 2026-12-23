---@omw-context none

---What sets off a stinger, which one plays, and what becomes of the music under it.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_stingers%.lua$' or '.'

package.path = table.concat({
  StrFormat('%s/content/h3lp_yours3lf/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  StrFormat('%s/tests/?.lua', root),
  package.path,
}, ';')

local boot = require('support.s3maphoreCore').boot

---@param actual any
---@param expected any
---@param message string
---@return nil
local function assertEqual(actual, expected, message)
  assert(
    actual == expected,
    StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual))
  )
end

local Score = [[{
  id = 'Score', priority = PlaylistPriority.Explore, tracks = { 'music/score.mp3' },
  isValidCallback = function() return not Playback.state.isInCombat end,
}]]

---A game with these playlists and music files, and a player who can do things.
---@param playlists string The Lua of each, one after the other.
---@param options? { files?: string[], settings?: table<string, any>, save?: table, visited?: table<string, true> }
local function play(playlists, options)
  options = options or {}
  local world = { bounty = 0, level = 1, quests = {}, ranks = {}, records = {}, sounds = {} }
  local PlaylistStates

  local game = boot {
    plays = true,
    playlists = { ['playlists/test.lua'] = StrFormat('return { %s }', playlists) },
    settings = options.settings,
    prepare = function(modules)
      modules['openmw.ambient'].playSoundFile = function(path)
        world.sounds[#world.sounds + 1] = path
      end
      modules['openmw.core'].dialogue = { journal = { records = world.records } }
      modules['openmw.core'].factions = { records = {} }
      modules['openmw.interfaces'].s3.lf.cellsVisited = options.visited
      local sendGlobalEvent = modules['openmw.core'].sendGlobalEvent
      modules['openmw.core'].sendGlobalEvent = function(name, data)
        if name ~= 'S3maphoreCellsVisited' then return sendGlobalEvent(name, data) end
        require 'scripts.s3.music.visitedPlaces'(data)
      end

      local player = modules['openmw.self'].type
      player.isDead = function() return world.dead == true end
      player.stats = {
        dynamic = player.stats.dynamic,
        level = function() return { current = world.level } end,
      }
      player.getCrimeLevel = function() return world.bounty end
      player.getFactions = function()
        local ids = {}
        for id in next, world.ranks do
          ids[#ids + 1] = id
        end
        return ids
      end
      player.getFactionRank = function(_, id) return world.ranks[id] end
      player.quests = function() return world.quests end

      local pathsWithPrefix = modules['openmw.vfs'].pathsWithPrefix
      modules['openmw.vfs'].pathsWithPrefix = function(prefix)
        if prefix:sub(1, 6) ~= 'music/' then return pathsWithPrefix(prefix) end
        local index, files = 0, options.files or {}
        return function()
          repeat
            index = index + 1
          until not files[index] or files[index]:sub(1, #prefix) == prefix
          return files[index]
        end
      end

      modules['scripts.s3.music.combatState'].onTargetsChanged = function(_, targets)
        PlaylistStates.isInCombat = targets[1] ~= nil
        local Manager = package.loaded['scripts.s3.music.musicManager']
        Manager.activePlaydeck = targets[1] and Manager.battlePlaylists or Manager.explorePlaylists
      end
    end,
  }
  PlaylistStates = package.loaded['scripts.s3.music.playlistState']
  world.game = game

  if options.save then game.script.engineHandlers.onLoad(options.save) end

  function world.heard() return table.concat(world.sounds, ' ') end

  ---Let time pass, so that the last stinger is long over.
  function world.wait() game.tick(20, 1) end

  ---@param name string
  function world.enter(name)
    local self = package.loaded['openmw.self']
    local before = self.cell
    self.cell = setmetatable({ id = name:lower(), name = name }, { __index = before })
    game.script.eventHandlers.S3LFCellChanged(before.id)
    game.script.eventHandlers.S3maphoreCellPresenceUpdated {
      cellId = self.cell.id,
      generation = world.generation(),
    }
    game.tick(4)
  end

  local requests = 0
  ---The number of the last question for what is in a cell: the first is asked by the start.
  function world.generation()
    requests = requests + 1
    return 1 + requests
  end

  ---@param id string
  ---@param finished? boolean
  ---@return nil
  function world.journal(id, finished)
    world.quests[id] = { finished = finished == true, id = id }
    game.script.engineHandlers.onQuestUpdate(id, 10)
  end

  ---@param targets table[]
  ---@param dead? boolean
  ---@return nil
  function world.fight(targets, dead)
    game.script.eventHandlers.OMWMusicCombatTargetsChanged {
      actor = {
        id = 'rat',
        isValid = function() return true end,
        type = { isDead = function() return dead == true end },
      },
      targets = targets,
    }
  end

  return world
end

---@param trigger string
---@param rest? string
---@return string
local function stinger(trigger, rest)
  return StrFormat(
    '{ id = %q, trigger = %q, tracks = { %q }, %s }',
    trigger,
    trigger,
    StrFormat('music/cue/%s.mp3', trigger),
    rest or ''
  )
end

---@return table<string, any>
local function saved(world) return world.game.script.engineHandlers.onSave() end

---The problems named so far, one after the other.
---@return string
local function problems()
  local found = {}
  for _, problem in ipairs(package.loaded['scripts.s3.music.loadProblems'].all()) do
    found[#found + 1] = StrFormat('%s: %s %s', problem.file, problem.reason, problem.detail or '')
  end
  return table.concat(found, '\n')
end

---@return nil
local function testDiscovery()
  local world = play(StrFormat('%s, %s', Score, stinger 'discovery'))
  world.game.start()
  assertEqual(world.heard(), '', 'the place a game starts in is no discovery')

  world.enter 'Balmora, Guild of Mages'
  assertEqual(world.heard(), 'music/cue/discovery.mp3', 'a new town')
  assertEqual(world.game.music.track, 'music/score.mp3', 'the score goes on')
  assertEqual(#world.game.music.played, 1, 'the score does not start over')

  world.wait()
  world.enter 'Balmora'
  world.wait()
  world.enter ''
  assertEqual(#world.sounds, 1, 'the same town by another door, and the wilderness')

  local places = saved(world).stingers.places
  assert(places.balmora and places['test cell'], 'what was found is saved')
  assert(not places['balmora, guild of mages'] and not places[''], 'houses are of their town')

  local again = play(StrFormat('%s, %s', Score, stinger 'discovery'), { save = saved(world) })
  assert(saved(again).stingers.places.balmora, 'a save made while the music loads forgets nothing')
  again.game.start()
  again.enter 'Balmora'
  assertEqual(again.heard(), '', 'found in the save')
  again.enter 'Ald-ruhn'
  assertEqual(#again.sounds, 1, 'not found in the save')
end

---A game that was played for long before there were stingers.
---@return nil
local function testOldSaves()
  local world = play(stinger 'discovery', {
    save = {},
    visited = {
      ['balmora, guild of mages'] = true,
      ['Esm3ExteriorCell:-3:-2'] = true,
      ['Esm3ExteriorCell:-2:-9'] = true,
      ['Esm3ExteriorCell:40:40'] = true,
    },
  })
  local outdoors = { [-3] = 'Balmora', [-2] = 'Seyda Neen', [5] = '' }
  package.loaded['openmw.world'] = {
    getCellById = function(id)
      local name = outdoors[tonumber(id:match ':(-?%d+):')]
      return { name = assert(name, 'no such cell') }
    end,
  }
  package.loaded['openmw.self'].object = {
    sendEvent = function(_, name, data) world.game.script.eventHandlers[name](data) end,
  }
  world.game.start()
  world.enter 'Balmora'
  assertEqual(world.heard(), '', 'the player was in a house there before')
  world.enter 'Seyda Neen'
  assertEqual(world.heard(), '', 'and only ever outdoors here')
  world.enter 'Vivec, Arena'
  assertEqual(#world.sounds, 1, 'a place that is new')
end

---@return nil
local function testLevelBountyAndPromotion()
  local world =
    play(table.concat({ Score, stinger 'levelUp', stinger 'bounty', stinger 'promotion' }, ', '))
  world.level, world.bounty, world.ranks.hlaalu = 12, 500, 3
  world.game.start()
  world.wait()
  assertEqual(world.heard(), '', 'what is already the case')

  world.level = 13
  world.game.tick(10, 0)
  assertEqual(world.heard(), '', 'nothing is looked at while the game is paused')
  world.game.tick(1, 1)
  assertEqual(world.heard(), 'music/cue/levelUp.mp3', 'a level')

  world.wait()
  world.bounty = 0
  world.wait()
  assertEqual(#world.sounds, 1, 'a bounty that is paid')
  world.bounty = 40
  world.wait()
  assertEqual(world.sounds[2], 'music/cue/bounty.mp3', 'a bounty')

  world.ranks.hlaalu = 4
  world.wait()
  assertEqual(world.sounds[3], 'music/cue/promotion.mp3', 'a higher rank')
  world.ranks['mages guild'] = 1
  world.wait()
  assertEqual(#world.sounds, 4, 'a new faction')
end

---@return nil
local function testQuests()
  local world = play(StrFormat('%s, %s', stinger 'questStarted', stinger 'questCompleted'))
  world.records.old = { questName = 'An Old Quest' }
  world.records.old_second = { questName = 'An Old Quest' }
  world.records.fresh = { questName = 'A Fresh Quest' }
  world.records.counter = { questName = '' }
  world.quests.old = { finished = false, id = 'old' }
  world.game.start()

  world.journal 'old'
  world.journal 'old_second'
  world.journal 'counter'
  assertEqual(world.heard(), '', 'known quests, another part of one, and what is no quest')

  world.journal 'fresh'
  assertEqual(world.heard(), 'music/cue/questStarted.mp3', 'a quest started')
  world.wait()
  world.journal 'fresh'
  assertEqual(#world.sounds, 1, 'a quest that goes on')
  world.journal('fresh', true)
  assertEqual(world.sounds[2], 'music/cue/questCompleted.mp3', 'a quest completed')
  world.wait()
  world.journal('fresh', true)
  assertEqual(#world.sounds, 2, 'a quest is completed once')

  world.records.epilogue = { questName = 'A Fresh Quest' }
  world.journal 'epilogue'
  world.wait()
  world.journal('epilogue', true)
  assertEqual(#world.sounds, 2, 'the journal has it as completed, whatever else belongs to it')
end

---@return nil
local function testFights()
  local world = play(stinger 'combatWon')
  world.game.start()

  world.fight({}, true)
  assertEqual(world.heard(), '', 'someone died, but not in a fight')
  world.fight { 'player' }
  world.fight({}, false)
  assertEqual(world.heard(), '', 'the enemy got away')
  world.fight { 'player' }
  world.fight({}, true)
  assertEqual(world.heard(), 'music/cue/combatWon.mp3', 'the enemy died')
end

---@return nil
local function testWhichOne()
  local world = play(table.concat({
    stinger('discovery', [[priority = 600]]),
    [[{ id = 'Vivec', trigger = 'discovery', priority = 300, tracks = { 'music/cue/vivec.mp3' },
      isValidCallback = function() return Playback.state.cellName == 'vivec, arena' end }]],
    [[{ id = 'Off', trigger = 'discovery', priority = 100, active = false,
      tracks = { 'music/cue/off.mp3' } }]],
    [[{ id = 'Own', trigger = 'My Trigger', tracks = { 'music/cue/own.mp3' } }]],
  }, ', '))
  world.game.start()
  world.enter 'Vivec, Arena'
  world.wait()
  world.enter 'Suran'
  assertEqual(world.heard(), 'music/cue/vivec.mp3 music/cue/discovery.mp3', 'priority, then rules')

  world.wait()
  local interface = world.game.script.interface
  assertEqual(interface.playStinger 'nobody has this', false, 'a trigger without a stinger')
  assertEqual(interface.playStinger 'my trigger', true, 'a trigger of another mod')
  world.wait()
  world.game.script.eventHandlers.S3maphoreStinger { trigger = 'MY TRIGGER' }
  assertEqual(#world.sounds, 4, 'the same by an event')
  assert(not pcall(interface.playStinger), 'without a name of a trigger')
end

---@return nil
local function testRest()
  local world = play(table.concat({
    stinger('one', [[stinger = { cooldown = 60 }]]),
    stinger 'two',
    stinger('three', [[stinger = { cooldown = 0 }]]),
  }, ', '))
  local sting = world.game.script.interface.playStinger
  assertEqual(sting 'one', false, 'before the game has started')
  world.game.start()

  assertEqual(sting 'one', true, 'the first')
  assertEqual(sting 'two', false, 'another right after it')
  world.game.tick(5, 1)
  assertEqual(sting 'two', true, 'another a little later')
  world.wait()
  assertEqual(sting 'one', false, 'within its own time')
  world.game.tick(50, 1)
  assertEqual(sting 'one', true, 'after its own time')
  world.game.tick(5, 1)
  assertEqual(sting 'three', true, 'without a time of its own')
  world.game.tick(5, 1)
  assertEqual(sting 'three', true, 'again')

  world.wait()
  world.dead = true
  assertEqual(sting 'two', false, 'the dead hear nothing')
  world.dead = false
  assertEqual(sting 'two', true, 'alive again')

  for _, setting in ipairs { 'StingersEnabled', 'MusicEnabled' } do
    local off = play(stinger 'two', { settings = { [setting] = false } })
    off.game.start()
    assertEqual(off.game.script.interface.playStinger 'two', false, StrFormat('no %s', setting))
  end
end

---@return nil
local function testReplacing()
  local world = play(table.concat({
    Score,
    [[{ id = 'Battle', priority = 150, tracks = { 'music/battle.mp3' },
      isValidCallback = function() return true end }]],
    stinger('levelUp', [[stinger = { mode = 'replace' }]]),
  }, ', '))
  local game, music = world.game, world.game.music
  game.start()

  assertEqual(game.script.interface.playStinger 'levelUp', true, 'it plays')
  assertEqual(music.track, 'music/cue/levelUp.mp3', 'instead of the score')
  assertEqual(world.heard(), '', 'and not over it')
  game.tick(20)
  game.script.eventHandlers.S3maphoreStateChanged(1)
  game.tick(20)
  assertEqual(music.track, 'music/cue/levelUp.mp3', 'nothing cuts it short')
  game.endTrack()
  assertEqual(music.track, 'music/score.mp3', 'the score is back')

  world.wait()
  game.script.interface.playStinger 'levelUp'
  world.fight { 'player' }
  game.tick(10)
  assertEqual(music.track, 'music/battle.mp3', 'a fight does cut it short')

  world.wait()
  game.script.interface.playStinger 'levelUp'
  game.tick(20)
  assertEqual(music.track, 'music/cue/levelUp.mp3', 'but not one that began in it')
  game.endTrack()
  assertEqual(music.track, 'music/battle.mp3', 'the fight goes on')
end

---Music that would start at once waits for a stinger that plays instead of it.
---@return nil
local function testMusicWaits()
  local world = play(table.concat({
    Score,
    [[{ id = 'Rain', priority = 300, interruptMode = INTERRUPT.Override,
      tracks = { 'music/rain.mp3' },
      isValidCallback = function() return Playback.state.weather == 'rain' end }]],
    stinger('levelUp', [[stinger = { mode = 'replace' }]]),
  }, ', '))
  local game, music = world.game, world.game.music
  game.start()

  game.script.interface.playStinger 'levelUp'
  game.script.eventHandlers.S3maphoreWeatherChanged 'rain'
  game.tick(20)
  assertEqual(music.track, 'music/cue/levelUp.mp3', 'the stinger goes on')
  game.endTrack()
  assertEqual(music.track, 'music/rain.mp3', 'and then the music that waited plays')
end

---What the playlist window and other mods do to stingers while the game runs.
---@return nil
local function testChanges()
  local world = play(table.concat({
    stinger('levelUp', [[priority = 300]]),
    [[{ id = 'Other', trigger = 'levelUp', priority = 400, tracks = { 'music/cue/other.mp3' } }]],
  }, ', '))
  world.game.start()
  local interface = world.game.script.interface
  local Catalog = package.loaded['scripts.s3.music.playlistCatalog']

  local draft = Catalog.draft 'Other'
  draft.properties.priority = 200
  Catalog.commit('Other', Catalog.delta('Other', draft))
  interface.playStinger 'levelUp'
  assertEqual(world.sounds[1], 'music/cue/other.mp3', 'one that was made more important')

  world.wait()
  interface.registerPlaylist {
    id = 'Late',
    priority = 100,
    tracks = { 'music/cue/late.mp3' },
    trigger = 'levelUp',
  }
  interface.playStinger 'levelUp'
  assertEqual(world.sounds[2], 'music/cue/late.mp3', 'one that another mod adds')

  world.wait()
  package.loaded['scripts.s3.music.playlistSets'].allows = function(id) return id == 'levelUp' end
  interface.playStinger 'levelUp'
  assertEqual(world.sounds[3], 'music/cue/levelUp.mp3', 'those of an add-on that is off are not')

  Catalog.delete 'Other'
  assertEqual(
    package.loaded['scripts.s3.music.musicManager'].registeredPlaylists.Other.priority,
    400,
    'an edit that is taken back'
  )
end

---@return nil
local function testApartFromTheRest()
  local world = play(
    table.concat({
      [[{ id = 'Score', priority = 1000, tracks = { 'music/score.mp3' },
      isValidCallback = function() return true end,
      fallback = { playlistChance = 1, playlists = { 'Cue' } } }]],
      [[{ id = 'Cue', trigger = 'one', priority = 1, tracks = { 'music/cue/one.mp3' } }]],
      -- An id that would take every song of the stingers for its own.
      [[{ id = 'stingers', priority = 900, isValidCallback = function() return true end }]],
    }, ', '),
    { files = { 'music/stingers/levelup/up.mp3' } }
  )
  world.game.start()
  world.game.endTrack()
  assertEqual(
    table.concat(world.game.music.played, ' '),
    'music/score.mp3 music/score.mp3',
    'music'
  )
  assert(problems():find('borrows from "Cue", which is a stinger', 1, true), problems())
end

---@return nil
local function testFolders()
  local world = play(Score, {
    files = {
      'music/stingers/.gitkeep',
      'music/stingers/discovery/.gitkeep',
      'music/stingers/level_up/b/two.mp3',
      'music/stingers/levelup/one.mp3',
      'music/stingers/lost.mp3',
      'music/stingers/questcompleted/notes.txt',
      'music/stingers/levlup/three.mp3',
    },
  })
  world.game.start()

  local Manager = package.loaded['scripts.s3.music.musicManager']
  assertEqual(#Manager.stingerPlaylists, 2, 'one for each trigger')
  local levelUp = Manager.registeredPlaylists['stingers/levelUp']
  assertEqual(levelUp.trigger, 'levelUp', 'the trigger, however the folder is written')
  assertEqual(
    table.concat(levelUp.tracks, ' '),
    'music/stingers/level_up/b/two.mp3 music/stingers/levelup/one.mp3',
    'its songs'
  )

  world.game.script.interface.playStinger 'levelUp'
  world.wait()
  world.game.script.interface.playStinger 'levelUp'
  world.wait()
  world.game.script.interface.playStinger 'levelUp'
  assert(
    world.sounds[1] ~= world.sounds[2] and world.sounds[1] == world.sounds[3],
    'not the same song twice in a row'
  )

  local named = problems()
  assert(named:find('music/stingers/: 1 song is in none', 1, true), named)
  assert(named:find('music/stingers/lost.mp3', 1, true), named)
  assert(named:find('music/stingers/questcompleted/: It has no songs', 1, true), named)
  assert(
    named:find('music/stingers/levlup/: Only another mod can set off "levlup"', 1, true),
    named
  )
  assert(not named:find('discovery/', 1, true), 'a folder that is only kept is no mistake')
end

---@return nil
local function testMistakes()
  local world = play(table.concat({
    Score,
    stinger('one', [[stinger = { mode = 'under' }]]),
    stinger('two', [[stinger = { coldown = 3 }]]),
    stinger('three', [[stinger = { cooldown = 'long' }]]),
    stinger('four', [[fallback = { playlists = { 'Score' } }]]),
    [[{ id = 'five', trigger = {}, tracks = { 'music/five.mp3' } }]],
    [[{ id = 'six', priority = 500, stinger = {}, isValidCallback = function() return true end }]],
  }, ', '))
  world.game.start()

  local named = problems()
  for _, expected in ipairs {
    '"one" cannot be used. Can not register playlist one: \'mode\' of a stinger',
    '\'stinger\' has nothing called coldown',
    '\'cooldown\' of a stinger must be a number',
    'a stinger cannot have a \'fallback\'',
    '\'trigger\' must be the name of a trigger',
    '\'stinger\' is only for one with a \'trigger\'',
  } do
    assert(named:find(expected, 1, true), StrFormat('%s\nis not in\n%s', expected, named))
  end
  assertEqual(world.game.music.track, 'music/score.mp3', 'the rest of the file plays')
end

testDiscovery()
testOldSaves()
testLevelBountyAndPromotion()
testQuests()
testFights()
testWhichOne()
testRest()
testReplacing()
testMusicWaits()
testChanges()
testApartFromTheRest()
testFolders()
testMistakes()

print 'S3maphore stinger tests passed'
