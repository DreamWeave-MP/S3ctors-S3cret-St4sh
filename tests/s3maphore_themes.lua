---@omw-context none

---Music for whoever the player is talking to: when it starts and ends, and what a folder becomes.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_themes%.lua$' or '.'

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

local People = {
  caius = {
    class = 'Agent',
    factions = { 'Blades' },
    race = 'Imperial',
    recordId = 'Caius Cosades',
  },
  guard = { class = 'Guard', factions = {}, race = 'Dark Elf', recordId = 'hlaalu guard' },
  priest = { class = 'Priest', factions = { 'Temple' }, race = 'Dark Elf', recordId = 'tuls valen' },
  vivec = { isCreature = true, recordId = 'vivec_god' },
}
for id, person in next, People do
  person.id = id
end

local Score = [[{
  id = 'Score', priority = PlaylistPriority.Marker, tracks = { 'music/score.mp3' },
  isValidCallback = function() return true end,
}]]

---@param playlists string The Lua of each, one after the other.
---@param options? { files?: string[], settings?: table<string, any> }
local function play(playlists, options)
  options = options or {}
  local modes = {}
  local game = boot {
    plays = true,
    playlists = { ['playlists/test.lua'] = StrFormat('return { %s }', playlists) },
    settings = options.settings,
    prepare = function(modules)
      local NPC = {
        classes = { records = { agent = {}, guard = {}, priest = {} } },
        getFactions = function(actor) return actor.factions end,
        objectIsInstance = function(actor) return not actor.isCreature end,
        races = { records = { ['dark elf'] = {}, imperial = {} } },
        records = {},
        stats = { dynamic = {} },
      }
      local Creature = { records = {} }
      for _, person in next, People do
        local records = person.isCreature and Creature.records or NPC.records
        records[person.recordId], records[person.recordId:lower()] = person, person
      end
      modules['openmw.types'].NPC, modules['openmw.types'].Creature = NPC, Creature
      modules['openmw.core'].factions = { records = { blades = {}, temple = {} } }
      modules['openmw.core'].magic.EFFECT_TYPE.Vampirism = 'vampirism'
      modules['openmw.interfaces'].UI =
        { MODE = { Dialogue = 'Dialogue', Interface = 'Interface' }, modes = modes }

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
      modules['scripts.s3.music.playlistRules'] = nil
    end,
  }
  local handlers = game.script.eventHandlers
  local world = { game = game, state = game.script.interface.state }

  ---Put windows on top of each other, as the game does. It stands still from then on.
  ---@param stack string[]
  ---@param arg? table
  ---@return nil
  function world.show(stack, arg)
    local old = modes[#modes]
    for index = 1, math.max(#modes, #stack) do
      modes[index] = stack[index]
    end
    handlers.UiModeChanged { arg = arg, newMode = stack[#stack], oldMode = old }
    game.tick(6, 0)
  end

  ---@param actor table
  ---@param type string
  ---@return nil
  function world.say(actor, type)
    handlers.DialogueResponse { actor = actor, type = type }
    game.tick(6, 0)
  end

  game.start()
  return world
end

---@param id string
---@param condition string
---@param rest? string
---@return string
local function theme(id, condition, rest)
  return StrFormat(
    '{ id = %q, priority = PlaylistPriority.Theme, interruptMode = INTERRUPT.Override, '
      .. 'tracks = { %q }, condition = %s, %s }',
    id,
    StrFormat('music/%s.mp3', id),
    condition,
    rest or ''
  )
end

---@return string
local function problems()
  local found = {}
  for _, problem in ipairs(package.loaded['scripts.s3.music.loadProblems'].all()) do
    found[#found + 1] = StrFormat('%s: %s', problem.file, problem.reason)
  end
  return table.concat(found, '\n')
end

---@return nil
local function testAConversation()
  local world =
    play(StrFormat('%s, %s', Score, theme('Caius', [[When.talkingTo { 'Caius Cosades' }]])))
  local music = world.game.music
  assertEqual(music.track, 'music/score.mp3', 'nobody to talk to')
  assertEqual(world.state.isTalking, false, 'nobody to talk to')

  world.say(People.caius, 'voice')
  world.say(People.caius, 'greeting')
  assertEqual(music.track, 'music/score.mp3', 'said in passing')

  world.show({ 'Dialogue' }, People.caius)
  assertEqual(music.track, 'music/Caius.mp3', 'the theme starts while the game stands still')
  assertEqual(world.state.speaker.recordId, 'caius cosades', 'who it is')
  assertEqual(world.state.speaker.race, 'imperial', 'their race')
  assert(world.state.isTalking and world.state.speaker.factions.blades, 'and faction')

  world.show { 'Dialogue', 'Barter' }
  world.show { 'Dialogue' }
  world.say(People.guard, 'voice')
  assertEqual(music.track, 'music/Caius.mp3', 'barter, and someone else who talks in passing')
  local plays = #music.played
  world.say(People.caius, 'topic')
  assertEqual(#music.played, plays, 'the theme does not start over with every topic')
  world.game.endTrack()
  assertEqual(music.track, 'music/Caius.mp3', 'it goes on for as long as they talk')

  world.show({ 'Dialogue' }, People.guard)
  assertEqual(music.track, 'music/score.mp3', 'someone else starts to talk')
  world.show({ 'Dialogue' }, People.caius)
  world.show {}
  assertEqual(music.track, 'music/score.mp3', 'it is over')
  assertEqual(world.state.speaker, nil, 'nobody is there')
end

---A theme does not wait for the silence between two songs, nor for a song to end.
---@return nil
local function testAtOnce()
  local world = play(
    StrFormat(
      '%s, %s',
      Score:gsub('priority', 'silenceBetweenTracks = { min = 90, max = 90 }, priority', 1),
      theme('Anyone', 'When.isTalking()')
    ),
    { settings = { ForceFinishTrack = true } }
  )
  local music = world.game.music
  package.loaded['scripts.s3.music.silenceManager'].time = 90
  music.track = nil
  world.game.tick(4)
  assertEqual(music.track, nil, 'it is quiet')
  world.show({ 'Dialogue' }, People.vivec)
  assertEqual(music.track, 'music/Anyone.mp3', 'one that starts at once')
end

---@return nil
local function testRules()
  local world = play(table.concat({
    Score,
    theme('Temple', [[When.talkingToFaction { 'Temple' }]]),
    theme('Guards', [[When.talkingToClass { 'Guard' }]]),
    theme('Imperials', [[When.talkingToRace { 'imperial' }]]),
    theme('God', [[When.talkingTo { 'vivec_god' }]]),
  }, ', '))
  local expected = { caius = 'Imperials', guard = 'Guards', priest = 'Temple', vivec = 'God' }
  for id, playlist in next, expected do
    world.show({ 'Dialogue' }, People[id])
    assertEqual(world.game.music.track, StrFormat('music/%s.mp3', playlist), id)
    world.show {}
    assertEqual(world.game.music.track, 'music/score.mp3', StrFormat('after %s', id))
  end
  assertEqual(problems(), '', 'nothing is wrong with them')
end

---@return nil
local function testNeverInAFight()
  local world = play(table.concat({
    Score,
    [[{ id = 'Battle', priority = 150, tracks = { 'music/battle.mp3' },
      isValidCallback = function() return true end }]],
    theme('Anyone', 'When.isTalking()'),
  }, ', '))
  local Manager = package.loaded['scripts.s3.music.musicManager']
  Manager.activePlaydeck = Manager.battlePlaylists
  world.show({ 'Dialogue' }, People.caius)
  assertEqual(world.game.music.track, 'music/battle.mp3', 'fighting')
end

---@return nil
local function testFolders()
  local world = play(Score, {
    files = {
      'music/themes/.gitkeep',
      'music/themes/caius cosades/quiet/one.mp3',
      'music/themes/caius cosades/two.mp3',
      'music/themes/cauis cosades/three.mp3',
      'music/themes/dark elf/elf.mp3',
      'music/themes/guard/guard.mp3',
      'music/themes/stray.mp3',
      'music/themes/temple/temple.mp3',
      'music/themes/tuls valen/cover.jpg',
      'music/themes/vivec_god/god.mp3',
    },
  })
  local track = world.game.music
  for id, expected in
    next,
    { guard = 'guard/guard', priest = 'temple/temple', vivec = 'vivec_god/god' }
  do
    world.show({ 'Dialogue' }, People[id])
    assertEqual(track.track, StrFormat('music/themes/%s.mp3', expected), id)
  end

  local Manager = package.loaded['scripts.s3.music.musicManager']
  local caius = Manager.registeredPlaylists['themes/caius cosades']
  assertEqual(#caius.tracks, 2, 'folders in it only sort the songs')
  assert(caius.priority < 250 and caius.priority > 200, 'ahead of places, and of no fight')
  assert(
    caius.priority < Manager.registeredPlaylists['themes/temple'].priority,
    'a person comes before their faction'
  )

  local named = problems()
  assert(named:find('music/themes/: 1 song is in none of its folders', 1, true), named)
  assert(named:find('music/themes/cauis cosades/: Nobody in your game has the ID', 1, true), named)
  assert(named:find('music/themes/tuls valen/: It has no songs', 1, true), named)
end

---@return nil
local function testMistakes()
  play(table.concat({
    Score,
    theme('Typo', [[When.all { When.isNot(When.talkingTo { 'cauis cosades' }) }]]),
    theme('Half', [[When.talkingToFaction { 'temple', 'tempel' }]]),
  }, ', '))
  local named = problems()
  for id, name in next, { Half = 'tempel', Typo = 'cauis cosades' } do
    local expected = StrFormat(
      'playlists/test.lua: Its playlist "%s" waits for someone who is not in your game: %s.',
      id,
      name
    )
    assert(named:find(expected, 1, true), StrFormat('%s\nis not in\n%s', expected, named))
  end
end

testAConversation()
testAtOnce()
testRules()
testNeverInAFight()
testFolders()
testMistakes()

print 'S3maphore theme tests passed'
