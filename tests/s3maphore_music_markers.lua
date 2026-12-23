---@omw-context none

---Music markers: which place the player is in, what plays there, and what is said about mistakes.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_music_markers%.lua$' or '.'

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

local Templates = {
  { id = 's3m_marker_small', name = '' },
  { id = 's3m_marker_medium', name = '' },
  { id = 's3m_marker_large', name = '' },
  { id = 's3m_marker_huge', name = '' },
}

---The markers that are shipped, and others.
---@param others? { id: string, name: string, model: string? }[]
---@return { id: string, name: string, model: string? }[]
local function activators(others)
  local result = {}
  for index = 1, #Templates do
    result[index] = Templates[index]
  end
  for index = 1, others and #others or 0 do
    result[#result + 1] = others[index]
  end
  return result
end

local Anywhere = [[return { { id = 'Explore', priority = PlaylistPriority.Explore,
  tracks = { 'music/explore.mp3' }, condition = When.all {} } }]]

---@param options table
---@return table game
local function start(options)
  options.plays, options.rules = true, true
  options.playlists = options.playlists or { ['playlists/explore.lua'] = Anywhere }
  options.settings = options.settings or { ForceFinishTrack = false }
  options.activators = activators(options.activators)
  local game = boot(options)
  game.script.engineHandlers.onLoad(options.saved)
  game.start()
  return game
end

---Go somewhere, and wait for the cells there to be looked through.
---@param game table
---@param cell table
---@param placements table[]
---@param x number
---@param y number
---@param z? number
---@param dt? number
---@return nil
local function goTo(game, cell, placements, x, y, z, dt)
  local gameSelf = require 'openmw.self' --[[@as table]]
  cell.name, cell.hasTag = cell.name or '', function() return false end
  gameSelf.cell, gameSelf.position = cell, { x = x, y = y, z = z or 0 }
  game.script.eventHandlers.S3LFCellChanged 'before'
  game.tick(4)

  for index = 1, #placements do
    local placement = placements[index]
    placement.id, placement.scale = tostring(index), placement.scale or 1
    placement.z = placement.z or 0
  end
  require('scripts.s3.music.placements').set(placements)
  local request = game.globalEvents[#game.globalEvents]
  game.script.eventHandlers.S3maphoreCellPresenceUpdated {
    cellId = cell.id,
    generation = request.data[3],
  }
  game.tick(12, dt)
end

---@param game table
---@param x number
---@param y number
---@param z? number
---@return nil
local function walkTo(game, x, y, z)
  require('openmw.self').position = { x = x, y = y, z = z or 0 }
  game.tick(30)
end

---@param x integer
---@param y integer
---@return table
local function outdoors(x, y)
  return { id = StrFormat('square %d, %d', x, y), isExterior = true, gridX = x, gridY = y }
end

---@return PlaylistState
local function state() return require 'scripts.s3.music.playlistState' end

---@return string[] problems As "what: why".
local function problems()
  local result = {}
  for index, problem in ipairs(require('scripts.s3.music.loadProblems').all()) do
    result[index] = StrFormat('%s: %s', problem.file, problem.reason)
  end
  return result
end

local Balmora = {
  'music/balmora/any.mp3',
  'music/balmora/combat/fight.mp3',
  'music/balmora/inner/square.mp3',
  'music/balmora/night/crickets.mp3',
}

---From a folder and a name to music, with nothing else written.
---@return nil
local function testAFolder()
  local game = start {
    activators = { { id = 'S3M_Marker_Large_Balmora', name = ' Music\\Balmora/ ' } },
    music = Balmora,
  }
  game.clock.hour = 12
  assertEqual(#problems(), 0, 'nothing is wrong')
  assertEqual(#game.messages, 0, 'nor announced')

  local manager = require 'scripts.s3.music.musicManager'
  local made = manager.registeredPlaylists
  assertEqual(made.Balmora.priority, 250, 'the songs beside the folders')
  assertEqual(made['Balmora/night'].priority, 249, 'come after the night')
  assertEqual(made['Balmora/inner'].priority, 246, 'which comes after the middle')
  assertEqual(made['Balmora/combat'].priority, 150, 'and battle is a battle playlist')
  assertEqual(made['Balmora/combat'].interruptMode, manager.INTERRUPT.Other, 'which acts as one')
  assertEqual(made['Balmora/outer'], nil, 'a folder that is not there makes nothing')

  local marker = { recordId = 's3m_marker_large_balmora', x = 4096, y = 4096 }
  goTo(game, outdoors(0, 0), { marker }, 0, 0)
  assertEqual(state().musicPlace, nil, 'the corner of the square is too far')
  assertEqual(game.music.track, 'music/explore.mp3', 'where the usual plays')

  local before = game.clock.real
  walkTo(game, 1000, 4096)
  assertEqual(state().musicPlace, 'balmora', 'in the place')
  assertEqual(state().atMarkerCenter, false, 'at the side of it')
  assert(state().musicPlaceSince >= before, 'since then')
  assertEqual(game.music.track, 'music/balmora/any.mp3', 'which has its own songs')

  walkTo(game, 3000, 4096)
  assertEqual(game.music.track, 'music/balmora/inner/square.mp3', 'and others in the middle')
  walkTo(game, 1000, 4096)
  game.clock.hour = 23
  walkTo(game, 999, 4096)
  assertEqual(game.music.track, 'music/balmora/night/crickets.mp3', 'and at night')

  manager.activePlaydeck = manager.battlePlaylists
  game.script.eventHandlers.S3maphoreStateChanged(1)
  game.tick(10)
  assertEqual(game.music.track, 'music/balmora/combat/fight.mp3', 'and in battle')
  walkTo(game, -4000, 4096)
  assertEqual(manager.desiredPlaylist, nil, 'but only there')
end

---Neither a song nor a silence has to end first, but a playlist that finishes its songs still does.
---@return nil
local function testAtOnce()
  local game = start {
    activators = { { id = 's3m_marker_small_a', name = 'A' } },
    music = { 'music/a/one.mp3' },
    playlists = {
      ['playlists/explore.lua'] = [=[return {
        { id = 'Explore', priority = 1000, tracks = { 'music/explore.mp3' }, condition = When.all {} },
        { id = 'Late', priority = 900, tracks = { 'music/late.mp3' },
          condition = When.timeOfDay(20, 24) },
        { id = 'Away', priority = 800, tracks = { 'music/away.mp3' },
          condition = When.all { When.timeOfDay(2, 4), When.isNot(When.musicMarker { 'a' }) } },
        { id = 'Quest', priority = 700, interruptMode = INTERRUPT.Never,
          tracks = { 'music/quest.mp3' }, condition = When.timeOfDay(5, 6) },
      }]=],
    },
    settings = { ForceFinishTrack = true },
  }
  game.clock.hour = 12
  goTo(game, outdoors(0, 0), { { recordId = 's3m_marker_small_a', x = 0, y = 0 } }, 5000, 0)
  assertEqual(game.music.track, 'music/explore.mp3', 'away from the marker')
  game.clock.hour = 21
  walkTo(game, 5001, 0)
  assertEqual(game.music.track, 'music/explore.mp3', 'other playlists wait for the song')
  game.clock.hour = 3
  walkTo(game, 5002, 0)
  assertEqual(game.music.track, 'music/explore.mp3', 'also one for everywhere but a marker')

  game.clock.hour = 12
  walkTo(game, 0, 0)
  assertEqual(game.music.track, 'music/a/one.mp3', 'a marker does not')
  walkTo(game, 5000, 0)
  assertEqual(game.music.track, 'music/explore.mp3', 'and neither does what comes after it')

  local silence = require 'scripts.s3.music.silenceManager'
  silence.time, game.music.track = 1000, nil
  game.tick(4)
  game.clock.hour = 21
  walkTo(game, 5001, 0)
  assertEqual(game.music.track, nil, 'other playlists wait for a silence to end')
  walkTo(game, 0, 0)
  assertEqual(game.music.track, 'music/a/one.mp3', 'a silence ends too')

  local manager = require 'scripts.s3.music.musicManager'
  local select = require 'scripts.s3.music.trackSelection'
  local made = manager.registeredPlaylists
  assertEqual(select.canSwitchPlaylist(made.Quest, made.A), false, 'one that finishes its songs')
end

---Only ones that say something else than before get playlists picked again.
---@return nil
local function testEdges()
  local game = start {
    activators = { { id = 's3m_marker_small_a', name = 'A' } },
    music = { 'music/a/one.mp3' },
  }
  local a = { recordId = 's3m_marker_small_a', x = 0, y = 0 }
  goTo(game, outdoors(0, 0), { a }, 1030, 0)

  local places = require 'scripts.s3.music.musicPlaces'
  local Place = require('scripts.s3.music.enum.stateChangedFlags').PLACE
  local gameSelf = require 'openmw.self'

  ---@param x number
  ---@return integer? flag
  local function step(x)
    gameSelf.position = { x = x, y = 0, z = 5000 }
    game.clock.real = game.clock.real + 1
    return places.update()
  end

  assertEqual(step(1030), nil, 'outside')
  assertEqual(step(1020), Place, 'a hill does not make it farther')
  assertEqual(step(1020), nil, 'said once')
  assertEqual(step(1100), nil, 'a little outside is still there')
  assertEqual(step(1130), Place, 'farther is not')
  assertEqual(step(1100), nil, 'nor is a little outside from there')
  assertEqual(step(510), Place, 'straight into the middle')
  assertEqual(state().atMarkerCenter, true, 'is the middle')
  assertEqual(step(550), nil, 'a little outside of that')
  assertEqual(step(570), Place, 'and out')
  assertEqual(step(550), nil, 'and not back yet')
end

---@return nil
local function testOverlaps()
  local game = start {
    activators = {
      { id = 's3m_marker_huge_city', name = 'City' },
      { id = 's3m_marker_small_inn', name = 'Inn' },
      { id = 's3m_marker_small_shop', name = 'Shop' },
      { id = 's3m_marker_medium_inn', name = 'inn' },
    },
    music = { 'music/city/a.mp3', 'music/inn/a.mp3', 'music/shop/a.mp3' },
  }
  goTo(game, outdoors(0, 0), {
    { recordId = 's3m_marker_huge_city', x = 1000, y = 0 },
    { recordId = 's3m_marker_small_inn', x = 1000, y = 0 },
    { recordId = 's3m_marker_small_shop', x = 2500, y = 0 },
    { recordId = 's3m_marker_medium_inn', x = 1000, y = 6000, scale = 0.5 },
  }, 1000, 3000)

  ---@param x number
  ---@param y number
  ---@return string?
  local function placeAt(x, y)
    walkTo(game, x, y)
    return state().musicPlace
  end

  assertEqual(state().musicPlace, 'city', 'around both')
  assertEqual(placeAt(1000, 100), 'inn', 'the smallest wins')
  assertEqual(placeAt(1780, 0), 'inn', 'and stays while the other is not clearly nearer')
  assertEqual(placeAt(1850, 0), 'shop', 'then the nearest')
  assertEqual(placeAt(1720, 0), 'shop', 'which stays in turn')
  assertEqual(placeAt(1000, 1200), 'city', 'back')
  assertEqual(placeAt(1000, 5100), 'inn', 'one place has markers in two spots, scaled')
  assertEqual(placeAt(1000, 4700), 'city', 'which reach half as far')
end

---The edge of the square next to a marker's is as far as it reaches.
---@return nil
local function testFarMarkers()
  local game = start {
    activators = { { id = 's3m_marker_huge_a', name = 'A' } },
    music = { 'music/a/one.mp3' },
  }
  local far = { recordId = 's3m_marker_huge_a', scale = 2, x = 16385, y = 0 }
  goTo(game, outdoors(1, 0), { far }, 8200, 0)
  assertEqual(state().musicPlace, 'a', 'in reach')
  goTo(game, outdoors(0, 0), {}, 8180, 0)
  assertEqual(state().musicPlace, 'a', 'and still, though its square is not looked through')
  assertEqual(game.music.track, 'music/a/one.mp3', 'with its songs')
  walkTo(game, 7000, 0)
  assertEqual(state().musicPlace, nil, 'until it is left')

  goTo(game, outdoors(1, 0), { far }, 8180, 0)
  assertEqual(state().musicPlace, nil, 'no matter how large it was made')
  assert(problems()[1]:find '^s3m_marker_huge_a: .*8192', 'which is said')
  goTo(game, outdoors(1, 0), { far }, 8180, 0)
  assertEqual(#problems(), 1, 'once')

  goTo(game, outdoors(1, 0), { far }, 8200, 0)
  goTo(game, outdoors(1, 0), {}, 8200, 0)
  assertEqual(state().musicPlace, nil, 'one that was taken away in sight is gone')
end

---@return nil
local function testIndoors()
  local game = start {
    activators = {
      { id = 's3m_marker_small_cellar', name = 'Cellar' },
      { id = 's3m_marker_small_attic', name = 'Attic' },
    },
    music = { 'music/cellar/a.mp3', 'music/attic/a.mp3' },
  }
  local cellar = { recordId = 's3m_marker_small_cellar', x = 0, y = 0, z = 0 }
  local attic = { recordId = 's3m_marker_small_attic', x = 0, y = 0, z = 1500 }
  local house = { id = 'house', name = 'House', isExterior = false }

  goTo(game, house, { cellar }, 90000, 0)
  assertEqual(state().musicPlace, 'cellar', 'one marker is for the whole cell')
  assertEqual(state().atMarkerCenter, false, 'though not all of it is the middle')

  goTo(game, { id = 'tower', name = 'Tower' }, { cellar, attic }, 0, 0, 100)
  assertEqual(state().musicPlace, 'cellar', 'the floor it is on')
  walkTo(game, 0, 0, 1400)
  assertEqual(state().musicPlace, 'attic', 'and the one above')
  walkTo(game, 0, 5000, 1400)
  assertEqual(state().musicPlace, 'attic', 'out of reach of both it is the nearest')
  assertEqual(game.music.track, 'music/attic/a.mp3', 'which plays')

  goTo(game, outdoors(0, 0), {}, 0, 0)
  assertEqual(state().musicPlace, nil, 'outside there is none')
end

---On the way through a door the markers of one cell must not be measured from the other.
---@return nil
local function testDoors()
  local game = start {
    activators = { { id = 's3m_marker_small_a', name = 'A' } },
    music = { 'music/a/one.mp3' },
  }
  goTo(game, outdoors(0, 0), { { recordId = 's3m_marker_small_a', x = 0, y = 0 } }, 0, 0)
  local since = state().musicPlaceSince

  local gameSelf = require 'openmw.self' --[[@as table]]
  gameSelf.cell = { id = 'house', name = 'House', hasTag = function() return false end }
  walkTo(game, 99999, 0)
  assertEqual(state().musicPlace, 'a', 'it stays while the new cell is looked through')
  goTo(game, gameSelf.cell, { { recordId = 's3m_marker_small_a', x = 0, y = 0 } }, 99999, 0)
  assertEqual(state().musicPlace, 'a', 'and there it is again')
  assertEqual(state().musicPlaceSince, since, 'without having been left')
end

---A new cell is known before anything is picked for it, also while a menu pauses the game.
---@return nil
local function testNoWrongSongFirst()
  local game = start {
    activators = { { id = 's3m_marker_small_a', name = 'A' } },
    music = { 'music/a/one.mp3' },
  }
  goTo(game, outdoors(0, 0), { { recordId = 's3m_marker_small_a', x = 0, y = 0 } }, 0, 0)
  assertEqual(game.music.track, 'music/a/one.mp3', 'it plays')
  local played = #game.music.played
  goTo(
    game,
    outdoors(5, 5),
    { { recordId = 's3m_marker_small_a', x = 45000, y = 45000 } },
    45000,
    45000
  )
  assertEqual(#game.music.played, played, 'the song goes on')

  goTo(game, outdoors(9, 9), {}, 80000, 80000, 0, 0)
  assertEqual(game.music.track, 'music/explore.mp3', 'somewhere else at once')
end

---What was left while it was quiet between two songs does not play the next one.
---@return nil
local function testAfterSilence()
  local game = start {
    activators = { { id = 's3m_marker_small_a', name = 'A' } },
    music = { 'music/a/one.mp3' },
  }
  goTo(game, outdoors(0, 0), { { recordId = 's3m_marker_small_a', x = 0, y = 0 } }, 0, 0)
  local silence = require 'scripts.s3.music.silenceManager'
  local gameSelf = require 'openmw.self' --[[@as table]]

  -- The song can end at any time between two looks at where the player is.
  for ticks = 1, 14 do
    gameSelf.position = { x = 0, y = 0, z = 0 }
    game.tick(40 + ticks)
    local played = #game.music.played

    silence.time, game.music.track = 1000, nil
    game.tick(4)
    gameSelf.position = { x = 5000, y = 0, z = 0 }
    game.tick(40)
    assertEqual(#game.music.played, played, 'it is quiet')

    silence.time = 0
    game.tick(20)
    assertEqual(game.music.played[played + 1], 'music/explore.mp3', 'then what belongs there plays')
  end
end

---@return nil
local function testAPlaylist()
  local files = {
    ['playlists/a.lua'] = Anywhere,
    ['playlists/b.lua'] = [[return {
      { id = 'Mod/Tavern', priority = PlaylistPriority.Never, interruptMode = INTERRUPT.Me,
        tracks = { 'music/ale.mp3' }, condition = When.all {} },
      { id = 'Brawl', priority = PlaylistPriority.BattleMod,
        tracks = { 'music/brawl.mp3' }, condition = When.region { 'nowhere' } },
    }]],
  }
  local game = start {
    activators = {
      { id = 's3m_marker_small_tavern', name = 'mod/tavern' },
      { id = 's3m_marker_small_brawl', name = 'Brawl' },
    },
    music = { 'music/mod/tavern/not this.mp3' },
    playlists = files,
  }
  assertEqual(#problems(), 0, 'nothing is wrong')
  local manager = require 'scripts.s3.music.musicManager'
  assertEqual(manager.registeredPlaylists['Brawl (marker)'].priority, 150, 'battle stays battle')

  goTo(game, outdoors(0, 0), { { recordId = 's3m_marker_small_tavern', x = 0, y = 0 } }, 0, 0)
  assertEqual(game.music.track, 'music/ale.mp3', 'its songs play')
  assertEqual(manager.chosenPlaylist.id, 'Mod/Tavern (marker)', 'for the marker')
  game.endTrack()
  assertEqual(game.music.track, 'music/ale.mp3', 'one after the other')

  local rows = require('scripts.s3.music.playlistCatalog').sections().Explore
  for index = 1, #rows do
    if rows[index].id == 'Mod/Tavern (marker)' then
      assertEqual(rows[index].status, '', 'and nothing in the window says otherwise')
    end
  end
end

---The window shows a playlist by its title, so that is what an author types.
---@return nil
local function testATitle()
  local game = start {
    activators = {
      { id = 's3m_marker_small_ruin', name = 'dwemer Ruins' },
      { id = 's3m_marker_small_id', name = 'ms/dwemer' },
      { id = 's3m_marker_small_temple', name = 'Temples' },
      { id = 's3m_marker_small_silent', name = 'Traders' },
    },
    missing = { ['music/gone.mp3'] = true },
    music = { 'music/temples/mine.mp3' },
    playlists = {
      ['playlists/a.lua'] = Anywhere,
      ['playlists/b.lua'] = [[return {
        { id = 'ms/dwemer', priority = PlaylistPriority.Never, interruptMode = INTERRUPT.Me,
          tracks = { 'music/dwemer.mp3' }, condition = When.all {} },
        { id = 'ms/temple', priority = PlaylistPriority.Never, interruptMode = INTERRUPT.Me,
          tracks = { 'music/temple.mp3' }, condition = When.all {} },
        { id = 'ms/traders', priority = PlaylistPriority.Never, interruptMode = INTERRUPT.Me,
          tracks = { 'music/gone.mp3' }, condition = When.all {} },
      }]],
    },
    yaml = {
      ['playlists/b_metadata.yaml'] = {
        playlists = {
          ['ms/dwemer'] = 'Dwemer Ruins',
          ['ms/temple'] = 'Temples',
          ['ms/traders'] = 'Traders',
        },
      },
    },
  }

  local made = require('scripts.s3.music.musicManager').registeredPlaylists
  assertEqual(made['dwemer Ruins (marker)'].fallback.playlists[1], 'ms/dwemer', 'by its title')
  assertEqual(made['ms/dwemer (marker)'].fallback.playlists[1], 'ms/dwemer', 'or by its ID')
  assertEqual(made.Temples.tracks[1], 'music/temples/mine.mp3', 'songs of the author come first')

  local said = problems()
  assertEqual(#said, 1, 'one of them has no music')
  assert(said[1]:find '^s3m_marker_small_silent: .*"Traders"', said[1])
  local _, reason = require('scripts.s3.music.playlistEditor.rightNow').describe {
    dirty = function() return false end,
    id = 'Traders (marker)',
    saved = {},
  }
  assertEqual(reason, 'Nothing it borrows from can play.', 'which the window says too')

  goTo(game, outdoors(0, 0), { { recordId = 's3m_marker_small_ruin', x = 0, y = 0 } }, 0, 0)
  assertEqual(game.music.track, 'music/dwemer.mp3', 'its songs play')
end

---What the player made of it in the window is there again after loading a saved game.
---@return nil
local function testSavedEdits()
  local options = {
    activators = {
      { id = 's3m_marker_small_town', name = 'Town' },
      { id = 's3m_marker_small_mine', name = 'MINE' },
    },
    music = { 'music/town/a.mp3', 'music/mine/not this.mp3' },
  }
  start(options)
  local catalog = require 'scripts.s3.music.playlistCatalog'
  local conditions = require 'scripts.s3.music.playlistConditions'

  local draft = catalog.draft 'Town'
  draft.properties.priority, draft.properties.tracks = 220, { 'music/other.mp3' }
  catalog.commit('Town', catalog.delta('Town', draft))
  catalog.commit('Mine', {
    condition = conditions.serialize(conditions.all { conditions.rule('region', { 'nowhere' }) }),
    kind = 'user',
    properties = { active = true, priority = 900, tracks = { 'music/my own.mp3' } },
  })
  options.saved = { playlistEditor = catalog.save() }

  local game = start(options)
  assertEqual(#problems(), 0, 'nothing is wrong')
  local made = require('scripts.s3.music.musicManager').registeredPlaylists
  assertEqual(made.Town.priority, 220, 'an edited playlist')

  goTo(game, outdoors(0, 0), { { recordId = 's3m_marker_small_town', x = 0, y = 0 } }, 0, 0)
  assertEqual(game.music.track, 'music/other.mp3', 'plays as it was edited')
  goTo(game, outdoors(9, 9), { { recordId = 's3m_marker_small_mine', x = 0, y = 0 } }, 0, 0)
  assertEqual(game.music.track, 'music/my own.mp3', 'and a marker can name one the player made')

  require('scripts.s3.music.playlistCatalog').delete 'Mine'
  game.tick(10)
  assertEqual(game.music.track, 'music/explore.mp3', 'until they delete it')
end

---@return nil
local function testMistakes()
  local game = start {
    activators = {
      { id = 's3m_marker_large_blank', name = '  ' },
      { id = 's3m_marker_big_town', name = 'Town' },
      { id = 's3m_marker_small', name = 'Town' },
      { id = 's3m_marker_large_typo', name = 'Twon' },
      { id = 's3m_marker_large_full', name = 'Full' },
      { id = 's3m_marker_large_twice', name = 'Twice' },
      { id = 's3m_marker_large_asked', name = 'Asked' },
      { id = 'my_marker', name = 'Town', model = 'meshes/EditorMarker.nif' },
      { id = 'a_door', name = 'Divine Marker', model = 'meshes/editormarker.nif' },
      { id = 's3m_speaker_band', name = 'Town', model = 'meshes/editormarker.nif' },
      { id = 'a_statue', name = 'Town', model = 'meshes/statue.nif' },
      { id = 's3m_marker_large_special', name = 'Special' },
    },
    music = {
      'music/town/a.mp3',
      'music/twice/night/a.mp3',
      'music/full/any.mp3',
      'music/full/day/a.mp3',
      'music/full/night/a.mp3',
      'music/special/a.mp3',
    },
    playlists = {
      ['playlists/explore.lua'] = Anywhere,
      ['playlists/night.lua'] = [[return { { id = 'Twice/night', priority = 900,
        tracks = { 'music/b.mp3' }, condition = When.all {} } }]],
      ['playlists/asks.lua'] = [[return { { id = 'Asks', priority = 200, tracks = { 'music/b.mp3' },
        condition = When.any { When.musicMarker { 'Asked', 'Gone' }, When.atMarkerCenter() } } }]],
    },
  }

  local said = problems()
  local expected = {
    '^s3m_marker_large_blank: .*no Name',
    '^s3m_marker_big_town: .*must start with',
    '^s3m_marker_small: "Town" was typed',
    '^playlists/asks.lua: .*"Asks".*"gone"',
    '^s3m_marker_large_typo: .*music/Twon/',
    '^music/Full/: .*day and night',
    '^s3m_marker_large_twice: .*"Twice/night"',
    '^my_marker: .*must start with',
    '^s3m_marker_large_special: .*"Special"',
  }
  for index = 1, #expected do
    assert(said[index] and said[index]:find(expected[index]), said[index] or expected[index])
  end
  assertEqual(#said, #expected, 'and nothing else')
  assertEqual(#game.messages, 1, 'which the player is told of')

  local blank = { recordId = 's3m_marker_huge', x = -10, y = 9000 }
  goTo(game, outdoors(0, 0), { blank }, 0, 0)
  assert(problems()[#said + 1]:find '^s3m_marker_huge: .*%-1, 1', 'one placed as it came')
  assertEqual(state().musicPlace, nil, 'does nothing')
end

---What is not used is not asked for.
---@return nil
local function testWithoutMarkers()
  local game = start {}
  local request = game.initialization().data[4]
  table.sort(request)
  assertEqual(#request, #Templates, 'only a marker placed without a name is looked for')

  goTo(game, outdoors(0, 0), {}, 0, 0)
  local gameSelf = require 'openmw.self' --[[@as table]]
  gameSelf.position = nil
  game.tick(30)
  assertEqual(game.music.track, 'music/explore.mp3', 'where the player is does not matter')
end

---@return nil
local function testPlaylistsOfOthers()
  local game = start {
    activators = { { id = 's3m_marker_smallPlace', name = 'A Place' } },
    playlists = {
      ['playlists/a.lua'] = Anywhere,
      ['playlists/b.lua'] = [[return {
        { id = 'Near', priority = 300, tracks = { 'music/near.mp3' },
          condition = When.musicMarker { 'A place' } },
        { id = 'Middle', priority = 200, tracks = { 'music/middle.mp3' },
          isValidCallback = function()
            return Playback.rules.musicMarker { ['a place'] = true } and Playback.state.atMarkerCenter
          end },
      }]],
    },
  }
  assertEqual(#problems(), 0, 'a marker without songs is fine when a playlist asks for it')
  goTo(game, outdoors(0, 0), { { recordId = 's3m_marker_smallplace', x = 0, y = 0 } }, 900, 0)
  assertEqual(game.music.track, 'music/near.mp3', 'which plays there')

  local choices = require 'scripts.s3.music.playlistEditor.choices'
  assertEqual(choices.list('MusicMarker')[1].label, 'A Place', 'the window offers it')
  assertEqual(choices.name('MusicMarker', 'a place'), 'A Place', 'by its name')
  assertEqual(choices.here 'marker', 'a place', 'and knows where the player is')
end

testAFolder()
testEdges()
testOverlaps()
testFarMarkers()
testIndoors()
testDoors()
testNoWrongSongFirst()
testAfterSilence()
testAtOnce()
testAPlaylist()
testATitle()
testSavedEdits()
testMistakes()
testWithoutMarkers()
testPlaylistsOfOthers()

print 'S3maphore music marker tests passed'
