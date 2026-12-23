---@omw-context none

---Rules about what is around the player: objects and people within a distance, and what the place is
---built from.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_nearby%.lua$' or '.'

package.path = table.concat({
  StrFormat('%s/content/h3lp_yours3lf/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?/init.lua', root),
  StrFormat('%s/tests/?.lua', root),
  package.path,
}, ';')

local boot = require('support.s3maphoreCore').boot
local recordStores = require 'support.recordStores'

local Nearby = 128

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

local Position = {}
Position.__index = Position
Position.__sub = function(a, b)
  return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, Position)
end
function Position:length2() return self.x * self.x + self.y * self.y + self.z * self.z end

---@param x number
---@param y? number
---@param z? number
---@return table
local function at(x, y, z) return setmetatable({ x = x, y = y or 0, z = z or 0 }, Position) end

---A game with nothing but what these rules read.
---@param records? table<string, table>
---@return table
local function world(records)
  for name in next, package.loaded do
    if name:find '^scripts%.s3%.music' or name:find '^openmw' then package.loaded[name] = nil end
  end

  local game = { actors = {}, clock = 0, looks = 0, now = 0, position = at(0) }
  local types = recordStores(records)
  types.NPC.objectIsInstance = function(actor) return actor.isPerson end
  types.Actor.isDead = function(actor) return actor.isDead == true end

  package.loaded['openmw.types'] = types
  package.loaded['openmw.nearby'] = { actors = game.actors }
  package.loaded['openmw.core'] = {
    getRealTime = function()
      game.clock = game.clock + 0.2
      return game.clock
    end,
    getSimulationTime = function() return game.now end,
    l10n = require('support.l10n').l10n,
  }
  package.loaded['openmw.self'] = setmetatable({ id = 'player' }, {
    __index = function(_, key)
      assertEqual(key, 'position', 'read of the player')
      game.looks = game.looks + 1
      return game.position
    end,
  })
  package.loaded['scripts.s3.music.playlistState'] = { objectsByRecord = {}, objectsByType = {} }

  package.loaded['scripts.s3.music.util'] = { makeReadOnly = function(values) return values end }

  game.state = package.loaded['scripts.s3.music.playlistState']
  game.placements = require 'scripts.s3.music.placements'
  game.objects = require 'scripts.s3.music.nearby.objects'
  game.people = require 'scripts.s3.music.nearby.people'
  game.pieces = require 'scripts.s3.music.nearby.pieces'
  game.records = require 'scripts.s3.music.nearby.records'

  local watcher = require 'scripts.s3.music.nearby.watcher'
  ---@param x number
  ---@return integer? flag
  function game.moveTo(x)
    game.position = at(x)
    return watcher.update(0.2)
  end
  return game
end

---@param recordId string
---@param x number
---@return S3maphorePlacement
local function placed(recordId, x)
  return {
    id = StrFormat('%s@%d', recordId, x),
    recordId = recordId,
    scale = 1,
    x = x,
    y = 0,
    z = 0,
  }
end

---@return nil
local function testComingNear()
  local game = world()
  local statues = { ['azura'] = true, ['boethiah'] = true, ['malacath'] = false }

  assertEqual(game.objects.near(statues, 1000), false, 'nothing was looked for yet')
  assertEqual(
    table.concat(
      (function(ids)
        table.sort(ids)
        return ids
      end)(assert(game.placements.takeRequest())),
      ' '
    ),
    'azura boethiah',
    'a rule that was not prepared has its objects looked for'
  )

  game.position = at(0)
  game.placements.set {
    placed('azura', 5000),
    placed('boethiah', -3000),
    placed('malacath', 0),
  }
  assertEqual(game.objects.near(statues, 1000), false, 'too far from both')
  assertEqual(game.moveTo(0), nil, 'which is nothing new')
  assertEqual(game.moveTo(3999), nil, 'just too far')
  assertEqual(game.moveTo(4001), Nearby, 'coming near')
  assertEqual(game.objects.near(statues, 1000), true, 'near')
  assertEqual(game.moveTo(3950), nil, 'a step back is not leaving')
  assertEqual(game.objects.near(statues, 1000), true, 'still near')
  assertEqual(game.moveTo(3899), Nearby, 'a tenth farther is')
  assertEqual(game.objects.near(statues, 1000), false, 'gone')
  assertEqual(game.moveTo(3950), nil, 'and coming back takes the whole way')
  assertEqual(game.moveTo(-3500), Nearby, 'one of the others, at once')

  -- Another place, where there is none.
  game.placements.set {}
  assertEqual(game.objects.near(statues, 1000), false, 'what was there is gone')
  assertEqual(game.moveTo(-3500), Nearby, 'which is news')
  assertEqual(game.moveTo(4500), nil, 'nothing is there any more')
end

---@return nil
local function testHeightCounts()
  local game = world()
  local lamp = { lamp = true }
  game.placements.set { { id = '1', recordId = 'lamp', scale = 1, x = 0, y = 0, z = 900 } }
  assertEqual(game.objects.near(lamp, 800), false, 'on another floor')
  assertEqual(game.objects.near(lamp, 900), true, 'farther up')
end

---Every place it is asked at, against doing it the long way.
---@return nil
local function testNoStepIsMissed()
  local game = world()
  local wells, state = { well = true }, 7
  local function random(most)
    state = (state * 48271) % 2147483647
    return state % most
  end

  local placements = {}
  for index = 1, 12 do
    placements[index] = placed('well', random(60000))
  end
  game.placements.set(placements)

  local x, expected, flagged = 0, false, 0
  game.objects.near(wells, 700)
  for _ = 1, 4000 do
    x = math.max(0, x + random(500) - 245)
    local reach, isNear = expected and 770 or 700, false
    for index = 1, #placements do
      if math.abs(placements[index].x - x) <= reach + 1e-6 then isNear = true end
    end
    local flag = game.moveTo(x)
    assertEqual(flag == Nearby, isNear ~= expected, StrFormat('news at %d', x))
    if flag then flagged = flagged + 1 end
    expected = isNear
    assertEqual(game.objects.near(wells, 700), expected, StrFormat('answer at %d', x))
  end
  assert(flagged > 10, 'the walk went by several of them')
end

---@return nil
local function testNothingAskedNothingDone()
  local game = world()
  for step = 1, 20 do
    assertEqual(game.moveTo(step * 1000), nil, 'no news')
  end
  assertEqual(game.looks, 0, 'the player is not even looked at')
  assertEqual(game.placements.isStale(), false, 'and nothing is looked for')

  -- What only a condition that is gone asked is not asked any longer.
  game.objects.near({ tree = true }, 100)
  collectgarbage()
  collectgarbage()
  local looks = game.looks
  game.moveTo(5)
  assertEqual(game.looks, looks, 'a question nobody asks any more')
end

---@return nil
local function testPeople()
  local game = world()
  local actors = game.actors
  for index = 1, 3 do
    actors[index] = { id = index, isPerson = true, position = at(100 * index) }
  end
  actors[4] = { id = 'player', isPerson = true, position = at(0) }
  actors[5] = { id = 'rat', isPerson = false, position = at(10) }
  actors[6] = { id = 'corpse', isDead = true, isPerson = true, position = at(10) }

  assertEqual(game.people.nearby(3, 300), true, 'three are close enough')
  assertEqual(game.people.nearby(4, 300), false, 'not the player, a rat or a corpse')
  assertEqual(game.people.nearby(3, 299), false, 'one is a step too far')
  assertEqual(game.moveTo(0), Nearby, 'there is a crowd')

  actors[3].position = at(331)
  game.now = 0.5
  assertEqual(game.moveTo(0), nil, 'they are not counted at every turn')
  actors[3].position = at(320)
  game.now = 1.5
  assertEqual(game.moveTo(0), nil, 'a step away is still among them')
  actors[3].position = at(331)
  game.now = 3
  assertEqual(game.moveTo(0), Nearby, 'a tenth farther is not')
  assertEqual(game.people.nearby(3, 300), false, 'two are no crowd')

  -- In another place they are counted without waiting.
  actors[3].position = at(0)
  game.placements.set {}
  assertEqual(game.people.nearby(3, 300), true, 'somewhere else')
end

---@return nil
local function testShareOfPieces()
  local game = world { Static = { 'dwrv_wall', 'dwrv_floor', 'rock' }, Door = { 'dwrv_door' } }
  local dwemer = { dwrv_door = true, dwrv_floor = true, dwrv_wall = true }
  assertEqual(game.pieces.make(dwemer, 0.5), false, 'nothing is there')

  game.state.objectsByType = { Door = 9, Static = 8 }
  game.state.objectsByRecord = { dwrv_door = 9, dwrv_floor = 1, dwrv_wall = 3, rock = 4 }
  assertEqual(game.pieces.make(dwemer, 0.5), true, 'half of the statics, whatever the doors are')
  assertEqual(game.pieces.make(dwemer, 0.51), false, 'and no more')

  game.state.objectsByType = { Static = 40 }
  game.state.objectsByRecord = { dwrv_wall = 3, rock = 37 }
  assertEqual(game.pieces.make(dwemer, 0.5), false, 'the next place is counted for itself')
end

---@return nil
local function testParts()
  local statics = {}
  for index = 1, 1200 do
    statics[index] = StrFormat('Terrain_Rock_%04d', index)
  end
  statics[#statics + 1] = 'Ex_Dae_Azura'
  local game = world {
    Activator = { { id = 'active_shrine_azura', name = 'Shrine of Azura' } },
    Static = statics,
    Weapon = { 'azura_star' },
  }

  local azura = game.records.matching { allowed = { 'azura' }, disallowed = {} }
  assertEqual(table.concat(azura.recordIds, ' '), 'ex_dae_azura active_shrine_azura', 'fixtures')
  local statue = game.records.matching { allowed = { 'azura' }, disallowed = { 'shrine' } }
  assertEqual(table.concat(statue.recordIds, ' '), 'ex_dae_azura', 'one is left out')
  local rocks = game.records.matching { allowed = { 'rock' }, disallowed = {} }
  assertEqual(rocks.count, 1200, 'all of them are counted')
  assertEqual(#rocks.recordIds, game.records.MostMatches, 'and only so many looked for')

  local mistake =
    require('scripts.s3.music.nearby.mistakes').patterns { allowed = { 'rock' }, disallowed = {} }
  assertEqual(
    mistake,
    '1200 kinds of object have an ID with rock. Only 1000 of them count.',
    'which is said'
  )

  local blank = game.records.matching { allowed = { '', 'Azura' }, disallowed = { ' ' } }
  assertEqual(#blank.recordIds, 2, 'an empty text is not in everything')
  assertEqual(game.records.matching({ allowed = { '' }, disallowed = {} }).count, 0, 'on its own')

  local parts = { allowed = { 'azura' }, disallowed = {} }
  assertEqual(game.objects.nearMatch(parts, 500), false, 'not known yet')
  game.placements.set { placed('active_shrine_azura', 100) }
  assertEqual(game.objects.nearMatch(parts, 500), true, 'near one of them')
end

---What `When` says, asked of the rules a playlist gets, from the cells it has looked through on.
---@return nil
local function testConditions()
  local game = world {
    Static = { 'ex_dae_azura', 'ex_dwrv_wall', 'in_dwrv_wall00', 'rock' },
  }
  local types, core = package.loaded['openmw.types'], package.loaded['openmw.core']
  types.NPC.stats, types.Actor.stats = {}, {}
  core.magic = { EFFECT_TYPE = {} }
  package.loaded['openmw.interfaces'] = {}
  package.loaded['openmw.self'] = {
    type = { quests = function() end, stats = { level = function() end } },
  }
  local playback = { rules = require('scripts.s3.music.playlistRules').rules }

  local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
  local Tilesets = require 'doc.tilesets'
  local When = require 'scripts.s3.music.playlistConditions.when'

  ---@param condition S3maphoreConditionNode
  ---@return fun(): boolean
  ---@return table<string, true> watched What is looked for from now on.
  local function compile(condition)
    local check = PlaylistConditions.compile(
      condition,
      playback,
      function(code, env) return setfenv(assert(loadstring(code)), env) end
    )
    local watched = {}
    for _, recordId in ipairs(game.placements.takeRequest() or {}) do
      watched[recordId] = true
    end
    return check, watched
  end

  local ofTileset, watched = compile(When.nearObject(Tilesets.Dwemer, 500))
  assert(watched.in_dwrv_wall00, 'the pieces of a tileset are looked for at once')
  local ofPart
  ofPart, watched = compile(When.nearObjectMatch({ allowed = { 'Dae' } }, 500))
  assert(watched.ex_dae_azura, 'and so is what a part of an ID stands for')
  assert(not watched.rock, 'and nothing else')

  game.placements.set { placed('in_dwrv_wall00', 1000), placed('ex_dae_azura', 5000) }
  assertEqual(ofTileset(), false, 'too far from the wall')
  game.position = at(900)
  assertEqual(ofTileset(), true, 'near the wall')
  assertEqual(ofPart(), false, 'too far from the statue')
  game.position = at(4900)
  assertEqual(ofTileset(), false, 'gone from the wall')
  assertEqual(ofPart(), true, 'near the statue')

  local share = compile(When.tilesetShare(Tilesets.Dwemer, 0.3))
  game.state.objectsByType = { Static = 10 }
  game.state.objectsByRecord = { in_dwrv_wall00 = 4, rock = 6 }
  assertEqual(share(), true, 'four in ten')

  local crowd = compile(When.peopleNearby(2, 500))
  game.actors[1] = { id = 1, isPerson = true, position = at(4900) }
  assertEqual(crowd(), false, 'one is no crowd')
  game.actors[2] = { id = 2, isPerson = true, position = at(4800) }
  game.now = 2
  assertEqual(crowd(), true, 'two are')
end

---@return nil
local function testLookingAt()
  world { Static = { 'ex_dae_azura' }, NPC = { 'fargoth' } }
  local hit
  local direction = { normalize = function(self) return self end }
  setmetatable(direction, { __mul = function(_, distance) return distance end })
  local from = setmetatable({}, { __add = function(_, distance) return distance end })
  package.loaded['openmw.camera'] = {
    getPosition = function() return from end,
    viewportToWorldVector = function() return direction end,
  }
  package.loaded['openmw.util'] = { vector2 = function() end }
  package.loaded['openmw.self'] = { object = 'player object' }
  package.loaded['openmw.nearby'].castRay = function(_, to, options)
    assertEqual(to, 8192, 'as far as a rule can ask')
    assertEqual(options.ignore, 'player object', 'past the player')
    return { hitObject = hit }
  end

  local lookedAt = require 'scripts.s3.music.nearby.lookedAt'
  assertEqual(lookedAt(), nil, 'the ground')
  hit = { recordId = 'ex_dae_azura' }
  assertEqual(lookedAt(), 'ex_dae_azura', 'a statue')
  hit = { recordId = 'fargoth' }
  assertEqual(lookedAt(), nil, 'somebody who walks off')
end

---@param condition string
---@param id string
---@return string
local function playlist(condition, id)
  return StrFormat(
    [[return { { id = %q, priority = 500, tracks = { 'music/%s.mp3' }, condition = %s } }]],
    id,
    id,
    condition
  )
end

local Explore =
  [[return { { id = 'Explore', priority = 1000, tracks = { 'music/explore.mp3' }, condition = When.all {} } }]]

---The whole player script, with what rules about nearby objects need.
---@param playlists table<string, string>
---@return table game
local function start(playlists)
  playlists['playlists/explore.lua'] = Explore
  local types = recordStores {
    Door = { 'in_dwrv_door' },
    Static = { 'ex_dae_azura', 'in_dwrv_wall00' },
  }
  types.Actor = {
    activeEffects = function()
      return { getEffect = function() return { magnitude = 0 } end }
    end,
    getSelectedSpell = function() end,
    getStance = function() return 0 end,
    isDead = function() return false end,
    isSwimming = function() return false end,
  }
  local game = boot {
    plays = true,
    playlists = playlists,
    modules = {
      ['openmw.types'] = types,
      ['scripts.s3.music.playlistRules'] = {
        rules = {
          nearObject = function(...) return require('scripts.s3.music.nearby.objects').near(...) end,
          nearObjectMatch = function(...)
            return require('scripts.s3.music.nearby.objects').nearMatch(...)
          end,
          tilesetShare = function(...) return require('scripts.s3.music.nearby.pieces').make(...) end,
        },
        clearCellCache = function() end,
        clearGlobalCombatTargetCache = function() end,
        clearJournalCache = function() end,
      },
    },
  }
  require('openmw.self').position = at(0)
  return game
end

---@return nil
local function testMusicFollows()
  local game = start {
    ['playlists/azura.lua'] = playlist([[When.nearObject({ 'Ex_Dae_Azura' }, 1000)]], 'azura'),
  }
  local Placements = require 'scripts.s3.music.placements'
  while not game.initialization() do
    game.tick(1)
  end
  assertEqual(game.initialization().data[4][1], 'ex_dae_azura', 'asked for with the first cell')

  Placements.set { placed('ex_dae_azura', 5000) }
  game.start()
  game.tick(60)
  assertEqual(game.music.track, 'music/explore.mp3', 'far away')
  require('openmw.self').position = at(4500)
  game.tick(60)
  assertEqual(game.music.track, 'music/azura.mp3', 'the music changes on the way there')
  require('openmw.self').position = at(3950)
  game.tick(60)
  assertEqual(game.music.track, 'music/azura.mp3', 'and stays for a step back')
  require('openmw.self').position = at(3000)
  game.tick(60)
  assertEqual(game.music.track, 'music/explore.mp3', 'and ends behind it')

  -- Nothing is picked while it is quiet, so what is near then has to be known when it no longer is.
  for frames = 1, 14 do
    require('openmw.self').position = at(3000)
    game.tick(60 + frames)
    assertEqual(game.music.track, 'music/explore.mp3', 'away again')

    local played = #game.music.played
    require('scripts.s3.music.silenceManager').time = 5
    game.music.track = nil
    game.tick(60)
    assertEqual(#game.music.played, played, 'it is quiet')
    require('openmw.self').position = at(4500)
    game.tick(600)
    assertEqual(game.music.played[played + 1], 'music/azura.mp3', 'the first song after silence')
  end
end

---@return nil
local function testMistakesAreNamed()
  local game = start {
    ['playlists/blank.lua'] = playlist([[When.nearObject({}, 1000)]], 'blank'),
    ['playlists/far.lua'] = playlist([[When.nearObject({ 'ex_dae_azura' }, 9000)]], 'far'),
    ['playlists/fine.lua'] = playlist(
      [[When.all {
        When.nearObject({ 'ex_dae_azura' }, 8192),
        When.nearObjectMatch({ allowed = { 'dwrv' } }, 500),
        When.tilesetShare({ 'in_dwrv_wall00' }, 0.4),
      }]],
      'fine'
    ),
    ['playlists/half.lua'] = playlist([[When.tilesetShare(Tilesets.Dwemer, 50)]], 'half'),
    ['playlists/ice.lua'] = playlist([[When.tilesetShare(Tilesets.Ice, 0.5)]], 'ice'),
    ['playlists/match.lua'] = playlist(
      [[When.nearObjectMatch({ allowed = { 'cheese' } }, 500)]],
      'match'
    ),
    ['playlists/none.lua'] = playlist(
      [=[When.nearObjectMatch({ allowed = { 'dwrv' }, disallowed = { 'in_' } }, 500)]=],
      'none'
    ),
    ['playlists/nothing.lua'] = playlist(
      [=[When.nearObjectMatch({ allowed = { '' } }, 500)]=],
      'nothing'
    ),
    ['playlists/part.lua'] = playlist(
      [=[When.nearObjectMatch({ allowed = { 'ex_dae', 'dwvr' } }, 500)]=],
      'part'
    ),
    ['playlists/nobody.lua'] = playlist([[When.peopleNearby(0, 500)]], 'nobody'),
    ['playlists/piece.lua'] = playlist([[When.tilesetShare({ 'in_dwrv_door' }, 0.5)]], 'piece'),
    ['playlists/typo.lua'] = playlist(
      [[When.any {
        When.nearObject({ 'ex_dae_azura', 'ex_dae_azurra', 'a', 'b', 'c' }, 1000),
        When.nearObject({ 'ex_dae_azura', 'ex_dae_azurra', 'a', 'b', 'c' }, 500),
      }]],
      'typo'
    ),
    ['playlists/unsaid.lua'] = playlist([[When.nearObject { 'ex_dae_azura' }]], 'unsaid'),
  }
  game.start()

  local problems, count = {}, 0
  for _, problem in ipairs(require('scripts.s3.music.loadProblems').all()) do
    assert(not problems[problem.file], StrFormat('%s is reported twice', problem.file))
    problems[problem.file] = StrFormat('%s %s', problem.reason, problem.detail or '')
    count = count + 1
  end

  local function names(file, text)
    local problem = problems[StrFormat('playlists/%s.lua', file)]
    assert(
      problem and problem:find(text, 1, true),
      StrFormat('%s: "%s" is not in "%s"', file, text, tostring(problem))
    )
  end
  names('blank', 'does not say which')
  names('far', 'distance must be from 1 to 8192')
  names('half', 'such as 0.5')
  names('ice', 'No Ice pieces are installed.')
  names('match', 'No object has an ID with cheese.')
  names('nobody', 'whole number from 1')
  names('none', 'Every object with dwrv in its ID is left out again.')
  names('nothing', 'does not say which')
  names('part', 'No object has an ID with dwvr.')
  names('piece', 'No building part has the ID in_dwrv_door.')
  names('typo', 'No object has the ID ex_dae_azurra, a, b and 1 more.')
  names('unsaid', 'argument')
  assertEqual(count, 12, 'and nothing is wrong with the rest')

  -- A rule that is compiled while a playlist is edited is up to the editor.
  local before = #require('scripts.s3.music.loadProblems').all()
  require('scripts.s3.music.playlistConditions.preparers').nearObject { 'nonsense' }
  assertEqual(#require('scripts.s3.music.loadProblems').all(), before, 'not a problem of a file')
end

testComingNear()
testHeightCounts()
testNoStepIsMissed()
testNothingAskedNothingDone()
testPeople()
testShareOfPieces()
testParts()
testConditions()
testLookingAt()
testMusicFollows()
testMistakesAreNamed()

print 'S3maphore nearby tests passed'
