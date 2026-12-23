---@omw-context none

---Music that comes from objects: what the player script finds, and what the global script plays.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_world_music%.lua$' or '.'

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

---The file and the reason of every problem, sorted.
---@return string[]
local function problems()
  local result = {}
  for _, problem in ipairs(require('scripts.s3.music.loadProblems').all()) do
    result[#result + 1] = StrFormat('%s: %s', problem.file, problem.reason)
  end
  table.sort(result)
  return result
end

local Playlists = {
  ['playlists/a.lua'] = [[return {
    { id = 'Explore', priority = PlaylistPriority.Explore, tracks = { 'music/one.mp3', 'music/two.mp3' },
      condition = When.isExploring() },
    { id = 'Mod/Tavern Songs', priority = PlaylistPriority.Never, interruptMode = INTERRUPT.Me, randomize = true,
      tracks = { 'music/ale.mp3', 'music/mead.mp3' }, condition = When.isExploring() },
    { id = 'Fight', priority = 150, tracks = { 'music/fight.mp3' }, condition = When.isInCombat() },
    { id = 'Empty', priority = PlaylistPriority.Never, interruptMode = INTERRUPT.Me, tracks = {}, condition = When.isExploring() },
  }]],
}

---@param options? table
local function start(options)
  options = options or {}
  options.plays, options.playlists = true, options.playlists or Playlists
  options.settings = options.settings or { FadeOutDuration = 3 }
  local game = boot(options)
  game.state = require 'scripts.s3.music.playlistState'
  game.manager = require 'scripts.s3.music.musicManager'
  game.start()

  ---@param name string
  ---@return any
  function game.toldGlobal(name)
    local event = game.sent(game.globalEvents, name)
    return event and event.data
  end

  ---@param name string
  ---@param data any
  function game.receive(name, data)
    game.script.eventHandlers[name](data)
    game.tick(10)
  end
  return game
end

---@return nil
local function testNothingToPlay()
  local game =
    start { activators = { { id = 's3m_speaker', name = '' }, { id = 'ex_bell', name = 'Bell' } } }
  assertEqual(game.manager.registeredPlaylists['Music in the World'], nil, 'no playlist is made')
  assertEqual(game.toldGlobal 'S3maphoreWorldMusicSources', nil, 'nothing is sent')
  assertEqual(game.toldGlobal 'S3maphoreWorldMusicListener', nil, 'at any time')
  assertEqual(game.initialization().data[4], nil, 'no object is looked for')
  assertEqual(#problems(), 0, 'and nothing is wrong')
end

---@return nil
local function testSources()
  local activators = {
    { id = 's3m_speaker', name = 'S3maphore Speaker' },
    { id = 's3m_speaker_folder', name = 'My Band' },
    { id = 's3m_speaker_playlist', name = 'mod/tavern songs' },
    { id = 's3m_speaker_title', name = 'Songs of the Tavern' },
    { id = 's3m_speaker_own', name = '' },
    { id = 'ex_gramophone', name = 'Gramophone' },
  }
  for _, record in ipairs(activators) do
    activators[record.id] = record
  end
  local game = start {
    activators = activators,
    music = {
      'music/my band/a.mp3',
      'music/my band/b.ogg',
      'music/my band/cover.jpg',
      'music/world/ex_gramophone/wax.mp3',
      'music/world/readme.txt',
      'music/world/s3m_speaker_own/own.mp3',
    },
    playlists = {
      ['playlists/a.lua'] = Playlists['playlists/a.lua'],
    },
    yaml = {
      ['playlists/names.yaml'] = {
        playlists = { ['Mod/Tavern Songs'] = 'Songs of the Tavern' },
      },
    },
  }
  assertEqual(table.concat(problems(), '\n'), '', 'nothing is wrong')

  local sources = game.toldGlobal 'S3maphoreWorldMusicSources'
  assertEqual(
    table.concat(sources.s3m_speaker_folder.tracks, ' '),
    'music/my band/a.mp3 music/my band/b.ogg',
    'a folder'
  )
  assertEqual(sources.s3m_speaker_folder.randomize, true, 'which is shuffled')
  assertEqual(
    table.concat(sources.s3m_speaker_playlist.tracks, ' '),
    'music/ale.mp3 music/mead.mp3',
    'a playlist'
  )
  assertEqual(#sources.s3m_speaker_title.tracks, 2, 'and one by the name the window shows')
  assertEqual(sources.s3m_speaker_own.isSpeaker, true, 'a speaker can have a folder of its own')
  assertEqual(
    sources.ex_gramophone.tracks[1],
    'music/world/ex_gramophone/wax.mp3',
    'so can anything'
  )
  assertEqual(sources.ex_gramophone.isSpeaker, false, 'whose size means nothing')
  assertEqual(sources.s3m_speaker, nil, 'the one to copy plays nothing')

  local watched = game.initialization().data[4]
  table.sort(watched)
  assertEqual(
    table.concat(watched, ' '),
    'ex_gramophone s3m_speaker_folder s3m_speaker_own s3m_speaker_playlist s3m_speaker_title',
    'they are looked for'
  )
  local playlist = game.manager.registeredPlaylists['Music in the World']
  assertEqual(playlist.silent, true, 'a playlist keeps the score quiet')
  assertEqual(playlist.priority, 210, 'before any place and after a battle')

  -- What is changed in the window is what plays from then on.
  local catalog = require 'scripts.s3.music.playlistCatalog'
  local draft = catalog.draft 'Mod/Tavern Songs'
  draft.properties.tracks = { 'music/wine.mp3' }
  draft.properties.randomize = false
  catalog.commit('Mod/Tavern Songs', catalog.delta('Mod/Tavern Songs', draft))
  game.tick(1)
  sources = game.toldGlobal 'S3maphoreWorldMusicSources'
  assertEqual(sources.s3m_speaker_playlist.tracks[1], 'music/wine.mp3', 'an edit is passed on')
  assertEqual(sources.s3m_speaker_playlist.randomize, false, 'with the order')

  draft.properties.active = false
  catalog.commit('Mod/Tavern Songs', catalog.delta('Mod/Tavern Songs', draft))
  game.tick(1)
  sources = game.toldGlobal 'S3maphoreWorldMusicSources'
  assertEqual(#sources.s3m_speaker_playlist.tracks, 0, 'a playlist that is off plays nowhere')

  draft.properties.active = true
  catalog.commit('Mod/Tavern Songs', catalog.delta('Mod/Tavern Songs', draft))
  game.tick(1)
  game.receive('S3maphoreSetPlaylistActive', { playlist = 'Mod/Tavern Songs', state = false })
  sources = game.toldGlobal 'S3maphoreWorldMusicSources'
  assertEqual(#sources.s3m_speaker_playlist.tracks, 0, 'nor one that a script switches off')
  game.receive('S3maphoreSetPlaylistActive', { playlist = 'Mod/Tavern Songs', state = true })
  sources = game.toldGlobal 'S3maphoreWorldMusicSources'
  assertEqual(#sources.s3m_speaker_playlist.tracks, 1, 'until it is on again')

  local count = #game.globalEvents
  game.tick(100)
  assertEqual(#game.globalEvents, count, 'nothing is sent while nothing changes')
end

---@return nil
local function testMistakes()
  local activators = {
    { id = 's3m_speaker_lost', name = 'No Such Thing' },
    { id = 's3m_speaker_nameless', name = '  ' },
    { id = 's3m_speaker_empty', name = 'Empty' },
    { id = 's3m_speaker_pictures', name = 'pictures' },
    { id = 's3m_speaker_right', name = 'mod/tavern songs' },
    { id = 's3m_speaker', name = 'Mod/Tavern Songs' },
    { id = 'S3M_SpeakerTavern', name = 'Mod/Tavern Songs' },
  }
  local game = start {
    activators = activators,
    music = {
      'music/pictures/cover.jpg',
      'music/world/loose.mp3',
      'music/world/typo_id/song.mp3',
      'music/world/unheard/readme.txt',
    },
  }
  local expected = {
    'music/world/: Songs right in this folder are not played. Put them in a folder named after the ID of what plays them.',
    'music/world/typo_id/: Nothing in the game has the ID "typo_id".',
    'music/world/unheard/: There are no songs in "music/world/unheard/".',
    's3m_speaker: Only a copy of the speaker plays. Its ID has to start with "s3m_speaker_".',
    's3m_speaker_empty: There are no songs in "Empty".',
    's3m_speaker_lost: There is no playlist and no folder in music called "no such thing".',
    's3m_speaker_nameless: It has no name. Name it after a playlist, or a folder in music.',
    's3m_speaker_pictures: There are no songs in "music/pictures/".',
    's3m_speakertavern: Only a copy of the speaker plays. Its ID has to start with "s3m_speaker_".',
  }
  assertEqual(table.concat(problems(), '\n'), table.concat(expected, '\n'), 'each mistake is named')
  assertEqual(#game.messages, 1, 'and the player is told')
  assert(
    game.toldGlobal('S3maphoreWorldMusicSources').s3m_speaker_right,
    'what is right still plays'
  )

  game.receive(
    'S3maphoreWorldMusicFailed',
    { recordId = 's3m_speaker_right', track = 'music/ale.mp3' }
  )
  game.receive(
    'S3maphoreWorldMusicFailed',
    { recordId = 's3m_speaker_right', track = 'music/ale.mp3' }
  )
  assertEqual(#problems(), 10, 'songs that do not play are a mistake too, once')
  assertEqual(#game.messages, 2, 'which the player is told')
end

---@return nil
local function testScore()
  local game = start {
    activators = { { id = 's3m_speaker_band', name = 'Mod/Tavern Songs' } },
  }
  assertEqual(game.music.track, 'music/one.mp3', 'the score plays')
  assertEqual(game.toldGlobal 'S3maphoreWorldMusicListener', nil, 'nobody listens')

  game.receive('S3maphoreWorldMusicNear', true)
  assertEqual(game.music.track, nil, 'it stops near the band')
  local listener = game.toldGlobal 'S3maphoreWorldMusicListener'
  assertEqual(listener.isListening, true, 'which may play')

  game.state.isInCombat, game.state.isExploring = true, false
  game.manager.activePlaydeck = game.manager.battlePlaylists
  game.script.eventHandlers.S3maphoreStateChanged(1)
  game.tick(10)
  assertEqual(game.music.track, 'music/fight.mp3', 'a battle is louder')
  assertEqual(game.toldGlobal('S3maphoreWorldMusicListener').isListening, false, 'the band stops')

  game.state.isInCombat, game.state.isExploring = false, true
  game.manager.activePlaydeck = game.manager.explorePlaylists
  game.script.eventHandlers.S3maphoreStateChanged(1)
  game.tick(10)
  assertEqual(game.music.track, nil, 'and after it')
  assertEqual(game.toldGlobal('S3maphoreWorldMusicListener').isListening, true, 'goes on')

  require('scripts.s3.music.player').listen { 'music/two.mp3' }
  game.tick(1, 0)
  assertEqual(
    game.toldGlobal('S3maphoreWorldMusicListener').isListening,
    false,
    'the window comes first, while paused'
  )
  require('scripts.s3.music.player').stop()
  game.tick(10)
  assertEqual(
    game.toldGlobal('S3maphoreWorldMusicListener').isListening,
    true,
    'until it is closed'
  )

  game.receive('S3maphoreWorldMusicNear', false)
  assert(game.music.track, 'the score is back further away')
  assertEqual(game.toldGlobal('S3maphoreWorldMusicListener').isListening, false, 'without the band')
end

---What played before is over first, however long it takes to fade or whoever started it.
---@return nil
local function testWaitsForTheScore()
  local track
  local game = start {
    activators = { { id = 's3m_speaker_band', name = 'Mod/Tavern Songs' } },
    modules = {
      ['openmw.ambient'] = {
        isMusicPlaying = function() return track ~= nil end,
        stopMusic = function() track = nil end,
        streamMusic = function(path)
          if path ~= '' then track = path end
        end,
      },
    },
  }
  game.receive('S3maphoreWorldMusicNear', true)
  game.tick(300)
  assertEqual(game.toldGlobal 'S3maphoreWorldMusicListener', nil, 'the band waits for the fade')
  track = nil
  game.tick(1)
  assertEqual(game.toldGlobal('S3maphoreWorldMusicListener').isListening, true, 'and then plays')

  track = 'music/special/triumph.mp3'
  game.tick(1)
  assertEqual(
    game.toldGlobal('S3maphoreWorldMusicListener').isListening,
    false,
    'music that a quest starts is not played over'
  )
end

---A long silence between two songs of the score does not keep a band waiting.
---@return nil
local function testSilenceBetweenSongs()
  local game = start { activators = { { id = 's3m_speaker_band', name = 'Mod/Tavern Songs' } } }
  local silence = require 'scripts.s3.music.silenceManager'
  silence.time, silence.lastTime = 500, game.clock.real
  game.music.track = nil
  game.tick(10)
  assertEqual(game.music.track, nil, 'the score is between two songs')
  game.receive('S3maphoreWorldMusicNear', true)
  assertEqual(
    game.toldGlobal('S3maphoreWorldMusicListener').isListening,
    true,
    'it starts right away'
  )
end

-- The global script, alone in a world of points on a line.
local Vector = {}
Vector.__index = Vector
function Vector.__sub(left, right) return setmetatable({ x = left.x - right.x }, Vector) end
function Vector:length() return math.abs(self.x) end

---@param x number
local function at(x) return setmetatable({ x = x }, Vector) end

---@param playerCount? integer
local function makeWorld(playerCount)
  local world = { events = {}, players = {}, says = {}, sounds = {}, soundOn = true, broken = {} }
  for index = 1, playerCount or 1 do
    local player = {
      cell = { isInSameSpace = function(cell, object) return object.cell == cell end },
      id = StrFormat('player%d', index),
      position = at(0),
    }
    player.sendEvent = function(_, name, data)
      world.events[#world.events + 1] = { data = data, name = name, player = player }
    end
    if index > 1 then player.cell = world.players[1].cell end
    world.players[index] = player
  end

  for name in next, package.loaded do
    if name:find '^scripts%.' or name:find '^openmw' or name:find '^doc%.' then
      package.loaded[name] = nil
    end
  end
  package.loaded['openmw.world'] = world
  package.loaded['openmw.types'] = {
    Actor = {
      isDead = function(object) return object.dead == true end,
      objectIsInstance = function(object) return object.isActor == true end,
    },
  }
  package.loaded['openmw.core'] = {
    getGMST = function(name)
      return ({ fAudioMaxDistanceMult = 50, fAudioVoiceDefaultMaxDistance = 60 })[name]
    end,
    sound = {
      isEnabled = function() return world.soundOn end,
      isSayActive = function(object) return world.sounds[object.id] ~= nil end,
      say = function(file, object)
        world.says[#world.says + 1] = file
        if not world.broken[file] then world.sounds[object.id] = file end
      end,
      stopSay = function(object) world.sounds[object.id] = nil end,
    },
  }

  local musicians = require 'scripts.s3.music.worldMusicians'
  local scale, placed = {}, {}

  ---@param id string
  ---@param x number
  ---@param fields? table
  function world.place(id, x, fields)
    local object = {
      cell = world.players[1].cell,
      count = 1,
      enabled = true,
      id = id,
      isValid = function() return true end,
      position = at(x),
      recordId = 'band',
    }
    for key, value in next, fields or {} do
      object[key] = value
    end
    scale[id] = fields and fields.scale or 1
    placed[#placed + 1] = object
    return object
  end

  function world.meet(object) musicians.meet(object) end

  function world.scan()
    local placements = {}
    for index, object in ipairs(placed) do
      musicians.see(object)
      placements[index] = { id = object.id, recordId = object.recordId, scale = scale[object.id] }
    end
    musicians.setPlacements(placements)
  end

  function world.clear() placed = {} end

  ---@param tracks? string[]
  ---@param fields? table
  function world.source(tracks, fields)
    local band = { isSpeaker = true, randomize = false, tracks = tracks or { 'a', 'b', 'c' } }
    for key, value in next, fields or {} do
      band[key] = value
    end
    musicians.setSources { band = band }
  end

  ---@param is boolean
  ---@param index? integer
  function world.listen(is, index)
    musicians.setListener { isListening = is, player = world.players[index or 1] }
  end

  ---@param seconds number
  function world.wait(seconds)
    for _ = 1, seconds * 4 do
      musicians.poll(0.25)
    end
  end

  ---What the last player to be told was told.
  function world.near()
    local last
    for _, event in ipairs(world.events) do
      if event.name == 'S3maphoreWorldMusicNear' then last = event.data end
    end
    return last
  end

  function world.playing()
    local result = {}
    for id, file in next, world.sounds do
      result[#result + 1] = StrFormat('%s=%s', id, file)
    end
    table.sort(result)
    return table.concat(result, ' ')
  end
  return world
end

---@return nil
local function testPlays()
  local world = makeWorld()
  world.source()
  world.place('one', 2000)
  world.scan()
  world.wait(5)
  assertEqual(world.near(), nil, 'nothing is near')
  assertEqual(world.playing(), '', 'or plays')

  world.players[1].position = at(1000)
  world.wait(0.25)
  assertEqual(world.near(), true, 'the player is told when it is')
  world.wait(5)
  assertEqual(world.playing(), '', 'it waits for the score')

  world.listen(true)
  world.wait(0.25)
  assertEqual(world.playing(), '', 'and a moment longer')
  world.wait(0.25)
  assertEqual(world.playing(), 'one=a', 'then the first song starts')
  world.wait(60)
  assertEqual(#world.says, 1, 'and is not started again')

  world.sounds = {}
  world.wait(0.5)
  assertEqual(world.playing(), '', 'there is a moment between two songs')
  world.wait(1)
  assertEqual(world.playing(), 'one=b', 'and the next one follows')
  for _ = 1, 2 do
    world.sounds = {}
    world.wait(2)
  end
  assertEqual(table.concat(world.says, ''), 'abca', 'in order, and over again')
end

---@return nil
local function testRange()
  local world = makeWorld()
  local player = world.players[1]
  world.source()
  local band = world.place('one', 0)
  world.scan()
  world.listen(true)

  local told = 0
  local function changes()
    local count = #world.events - told
    told = #world.events
    return count
  end

  player.position = at(1199)
  world.wait(3)
  assertEqual(changes(), 1, 'it is heard once the player is near')
  for step = 1, 10 do
    player.position = at(step % 2 == 0 and 1190 or 1790)
    world.wait(0.25)
  end
  assertEqual(changes(), 0, 'walking about the border changes nothing')
  assertEqual(#world.says, 1, 'and the song goes on')

  player.position = at(1801)
  world.wait(0.25)
  assertEqual(world.near(), false, 'further off it is over')
  assertEqual(world.playing(), '', 'and stops')
  player.position = at(1500)
  world.wait(5)
  assertEqual(world.near(), false, 'the way back has to be nearer')

  player.position = at(100)
  world.wait(3)
  assertEqual(world.playing(), 'one=b', 'where the next song plays')
  player.cell = { isInSameSpace = function() return false end }
  world.wait(0.25)
  assertEqual(world.near(), false, 'another place is never near')
  player.cell = band.cell
  world.wait(3)
  assertEqual(world.near(), true, 'and the same one is')

  for field, value in next, { count = 0, dead = true, enabled = false } do
    local before = band[field]
    world.clear()
    world = makeWorld()
    world.source()
    band = world.place('one', 0, { isActor = true })
    world.scan()
    world.listen(true)
    world.wait(3)
    assertEqual(world.playing(), 'one=a', 'someone plays')
    band[field] = value
    world.wait(0.25)
    assertEqual(world.playing(), '', StrFormat('until %s is %s', field, tostring(value)))
    assertEqual(world.near(), false, 'and is not near any more')
    band[field] = before
  end
end

---@return nil
local function testScale()
  for _, case in ipairs {
    { scale = 2, heard = 2399, unheard = 2401, isSpeaker = true },
    { scale = 0.5, heard = 599, unheard = 601, isSpeaker = true },
    { scale = 2, heard = 1199, unheard = 1201, isSpeaker = false },
  } do
    local world = makeWorld()
    world.source(nil, { isSpeaker = case.isSpeaker })
    world.place('one', 0, { scale = case.scale })
    world.players[1].position = at(case.unheard)
    world.scan()
    world.wait(1)
    assertEqual(world.near(), nil, 'a marker is heard as far as it is large')
    world.players[1].position = at(case.heard)
    world.wait(1)
    assertEqual(world.near(), true, 'and no less')
  end
end

---@return nil
local function testNearestFew()
  local world = makeWorld()
  world.source()
  world.place('far', 900)
  world.place('middle', 500)
  world.place('close', 100)
  world.scan()
  world.listen(true)
  world.wait(4)
  assertEqual(world.playing(), 'close=a middle=a', 'the nearest two play')

  world.players[1].position = at(520)
  world.wait(4)
  assertEqual(world.playing(), 'close=a middle=a', 'a little nearer is not enough to take over')
  world.players[1].position = at(900)
  world.wait(4)
  assertEqual(world.playing(), 'far=a middle=a', 'much nearer is')
end

---@return nil
local function testQuiet()
  local world = makeWorld()
  world.source()
  world.place('one', 100)
  world.scan()
  world.listen(true)
  world.wait(3)
  assertEqual(world.playing(), 'one=a', 'it plays')
  world.listen(false)
  assertEqual(world.playing(), '', 'and stops at once, even while the game is paused')
  assertEqual(world.near(), true, 'though it is still near')
  world.wait(10)
  assertEqual(#world.says, 1, 'until it may play again')
  world.listen(true)
  world.wait(3)
  assertEqual(world.playing(), 'one=b', 'with the next song')

  world.clear()
  world.scan()
  assertEqual(world.playing(), '', 'it stops where it is no longer')
  assertEqual(world.near(), false, 'and the player is told at once')
end

---What happens after the cells were looked through.
---@return nil
local function testLateArrivals()
  local world = makeWorld()
  world.source()
  world.scan()
  world.listen(true)
  local gramophone = world.place('repaired', 100, { scale = 0.5 })
  world.clear()
  world.meet(gramophone)
  world.meet(gramophone)
  world.meet(world.place('chair', 0, { recordId = 'chair' }))
  world.wait(1)
  assertEqual(world.playing(), 'repaired=a', 'what a script switches on plays')
  world.players[1].position = at(1001)
  world.wait(0.25)
  assertEqual(world.near(), false, 'as far as it is large')

  world = makeWorld()
  world.source()
  local bard = world.place('bard', 100, { isActor = true })
  world.scan()
  world.listen(true)
  world.wait(1)
  world.clear()
  for step = 1, 4 do
    world.players[1].position, bard.position = at(8000 * step), at(8000 * step)
    world.scan()
    world.wait(1)
    assertEqual(world.playing(), 'bard=a', 'a bard who comes along plays on')
  end
  bard.cell = {}
  world.scan()
  assertEqual(world.playing(), '', 'until they part')
  assertEqual(world.near(), false, 'and are no longer near')
end

---@return nil
local function testTalkingFirst()
  local world = makeWorld()
  world.source()
  world.place('bard', 100, { isActor = true })
  world.scan()
  world.listen(true)
  world.sounds.bard = 'hello'
  world.wait(5)
  assertEqual(world.playing(), 'bard=hello', 'a bard finishes the sentence')
  world.sounds = {}
  world.wait(0.25)
  assertEqual(world.playing(), 'bard=a', 'and plays')
end

---@return nil
local function testBrokenSongs()
  local world = makeWorld()
  world.source { 'a', 'b', 'c', 'd' }
  world.broken = { a = true, b = true, c = true }
  world.place('one', 100)
  world.scan()
  world.listen(true)
  world.wait(12)
  assertEqual(world.playing(), 'one=d', 'songs that cannot play are passed over')

  world.broken.d = true
  world.sounds = {}
  world.wait(20)
  assertEqual(world.near(), false, 'with none left it is no longer near')
  local failures = {}
  for _, event in ipairs(world.events) do
    if event.name == 'S3maphoreWorldMusicFailed' then failures[#failures + 1] = event.data end
  end
  assertEqual(#failures, 1, 'which is said once')
  assertEqual(failures[1].recordId, 'band', 'by record')

  world.source { 'd' }
  world.broken = {}
  world.wait(3)
  assertEqual(world.playing(), 'one=d', 'and it is tried again after a change')
end

---@return nil
local function testShuffle()
  local world = makeWorld()
  world.source({ 'a', 'b', 'c' }, { randomize = true })
  world.place('one', 100)
  world.scan()
  world.listen(true)
  for _ = 1, 60 do
    world.wait(3)
    world.sounds = {}
  end
  assert(#world.says >= 40, 'many songs were played')
  for index = 2, #world.says do
    assert(world.says[index] ~= world.says[index - 1], 'and none twice in a row')
  end
end

---@return nil
local function testTwoPlayers()
  local world = makeWorld(2)
  world.source()
  world.place('one', 0)
  world.players[2].position = at(5000)
  world.scan()
  world.listen(true, 1)
  world.wait(3)
  assertEqual(#world.events, 1, 'only the player it is near to is told')
  assertEqual(world.events[1].player, world.players[1], 'by name')

  world.players[2].position = at(10)
  world.listen(true, 2)
  world.wait(3)
  assertEqual(#world.says, 1, 'it plays once for both')
  world.listen(false, 1)
  assertEqual(world.playing(), 'one=a', 'and as long as anyone listens')
end

---@return nil
local function testNoSound()
  local world = makeWorld()
  world.soundOn = false
  world.source()
  world.place('one', 0)
  world.scan()
  world.listen(true)
  world.wait(5)
  assertEqual(#world.says + #world.events, 0, 'without sound nothing happens')
end

testNothingToPlay()
testSources()
testMistakes()
testScore()
testWaitsForTheScore()
testSilenceBetweenSongs()
testPlays()
testRange()
testScale()
testNearestFew()
testQuiet()
testLateArrivals()
testTalkingFirst()
testBrokenSongs()
testShuffle()
testTwoPlayers()
testNoSound()

print 'S3maphore world music tests passed'
