---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_initialization%.lua$' or '.'

package.path = table.concat({
  StrFormat('%s/content/h3lp_yours3lf/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  package.path,
}, ';')

---@diagnostic disable-next-line: undefined-global
local Bit = bit32 or require 'bit'

local PLAYLIST_COUNT = 10
local TICK = 0.016

local function noop() end

local function assertEqual(actual, expected, message)
  assert(
    actual == expected,
    StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual))
  )
end

local function makeSection(values)
  local section = {}
  function section:get(key) return values[key] end
  function section:set(key, value) values[key] = value end
  function section:asTable() return values end
  function section:setLifeTime() end
  function section:subscribe() end
  return section
end

local function bootCore()
  for name in next, package.loaded do
    if name:find '^scripts%.' or name:find '^openmw' or name:find '^doc%.' then
      package.loaded[name] = nil
    end
  end

  local log, messages, globalEvents, localEvents = {}, {}, {}, {}

  local cell = {
    id = 'test cell',
    name = 'Test Cell',
    isExterior = false,
    hasWater = false,
    hasTag = function() return false end,
  }

  local stat = function() return { base = 1, current = 1, modified = 1 } end
  local actor = {
    activeEffects = function()
      return { getEffect = function() return { magnitude = 0 } end }
    end,
    getSelectedSpell = noop,
    getStance = function() return 0 end,
    isDead = function() return false end,
    isSwimming = function() return false end,
    stats = { dynamic = { health = stat }, level = stat },
  }

  local self = {
    id = 'player',
    object = 'player object',
    cell = cell,
    controls = {},
    type = {
      isDead = actor.isDead,
      stats = actor.stats,
    },
    sendEvent = function(_, name, data)
      localEvents[#localEvents + 1] = { name = name, data = data }
    end,
  }

  local files = {}
  for index = 1, PLAYLIST_COUNT do
    files[index] = StrFormat('playlists/test%02d.lua', index)
  end

  local settings = { MusicEnabled = true, DebugEnable = false, FadeOutDuration = 1 }
  local modules = {
    ['openmw.ambient'] = {
      isMusicPlaying = function() return false end,
      stopMusic = noop,
      streamMusic = noop,
    },
    ['openmw.async'] = { callback = function(_, callback) return callback end },
    ['openmw.core'] = {
      API_REVISION = 0,
      getGameTime = function() return 0 end,
      getRealTime = function() return 1 end,
      magic = { EFFECT_TYPE = { Levitate = 'levitate' } },
      quit = noop,
      sendGlobalEvent = function(name, data)
        globalEvents[#globalEvents + 1] = { name = name, data = data }
      end,
      sound = { isEnabled = function() return true end },
    },
    ['openmw.debug'] = {
      isAIEnabled = function() return true end,
      isCollisionEnabled = function() return true end,
    },
    ['openmw.input'] = { KEY = { F4 = 4, F8 = 8 } },
    ['openmw.interfaces'] = {
      s3 = { lf = { health = stat(), magicka = stat(), fatigue = stat() } },
    },
    ['openmw.markup'] = {},
    ['openmw.nearby'] = { actors = {} },
    ['openmw.self'] = self,
    ['openmw.storage'] = {
      LIFE_TIME = { GameSession = 1 },
      globalSection = function() return makeSection {} end,
      playerSection = function(name)
        return makeSection(name == 'SettingsS3Music' and settings or {})
      end,
    },
    ['openmw.types'] = { Actor = actor },
    ['openmw.util'] = {
      bitAnd = Bit.band,
      bitXor = Bit.bxor,
      loadCode = function(code, env) return setfenv(assert(loadstring(code)), env) end,
    },
    ['openmw.vfs'] = {
      fileExists = function() return true end,
      open = function(path)
        local code = StrFormat(
          [[return { {
            id = %q,
            priority = PlaylistPriority.Explore,
            tracks = { 'music/test.mp3' },
            isValidCallback = function() return true end,
          } }]],
          path
        )
        return {
          read = function() return code end,
          close = function() return true end,
        }
      end,
      pathsWithPrefix = function(prefix)
        local index = 0
        return function()
          if prefix ~= 'playlists/' then return end
          index = index + 1
          return files[index]
        end
      end,
    },
    ['openmw.ui'] = {
      showMessage = function(message) messages[#messages + 1] = message end,
    },
    ['openmw_aux.util'] = { callEventHandlers = noop },
    ['scripts.s3.music.banner'] = { layout = { props = {}, content = {} }, update = noop },
    ['scripts.s3.music.combatState'] = {
      actorIsInCombat = function() return false end,
      batchPoll = noop,
      resetPollCycle = noop,
    },
    ['scripts.s3.music.playlistEditor'] = { init = noop, refresh = noop },
    ['scripts.s3.music.playlistEditor.displayTier'] = {},
    ['scripts.s3.music.playlistRules'] = {
      rules = {},
      clearCellCache = noop,
      clearGlobalCombatTargetCache = noop,
      clearJournalCache = noop,
    },
    ['scripts.s3.spellUtil'] = {},
  }
  for name, module in next, modules do
    package.loaded[name] = module
  end

  local realPrint = print
  print = function(message) log[#log + 1] = message end
  local ok, script = pcall(require, 'scripts.s3.music.core')
  print = realPrint
  assert(ok, script)

  local game = { script = script, log = log, messages = messages }

  function game.tick(count, dt)
    print = function(message) log[#log + 1] = message end
    local tickOk, err = pcall(function()
      for _ = 1, count do
        script.engineHandlers.onUpdate(dt or TICK)
      end
    end)
    print = realPrint
    assert(tickOk, err)
  end

  function game.logged(text)
    local count = 0
    for index = 1, #log do
      if log[index]:find(text, 1, true) then count = count + 1 end
    end
    return count
  end

  function game.sent(events, name)
    local found
    for index = 1, #events do
      if events[index].name == name then found = events[index] end
    end
    return found
  end

  function game.initialization() return game.sent(globalEvents, 'S3maphoreInitializationComplete') end

  function game.trackChange() return game.sent(localEvents, 'S3maphoreTrackChanged') end

  function game.answerPresence()
    script.eventHandlers.S3maphoreCellPresenceUpdated {
      cellId = cell.id,
      generation = game.initialization().data[3],
    }
  end

  return game
end

local function assertMusicStarts(name, interrupt)
  local game = bootCore()
  game.tick(PLAYLIST_COUNT / 2)
  assertEqual(game.initialization(), nil, StrFormat('%s: still loading', name))

  if interrupt then interrupt(game.script) end

  game.tick(PLAYLIST_COUNT)
  assertEqual(game.logged '10 playlists loaded', 1, StrFormat('%s: playlists loaded', name))
  assert(game.initialization(), StrFormat('%s: presence was never requested', name))

  game.answerPresence()
  game.tick(5)
  assert(game.trackChange(), StrFormat('%s: no track was started', name))
end

assertMusicStarts 'uninterrupted'
assertMusicStarts(
  'quest update',
  function(script) script.engineHandlers.onQuestUpdate('test quest', 10) end
)
assertMusicStarts('skip track', function(script) script.eventHandlers.S3maphoreSkipTrack() end)
assertMusicStarts('death', function(script) script.eventHandlers.Died() end)

local function testPresenceStall()
  local game = bootCore()
  game.tick(PLAYLIST_COUNT + 1)
  assert(game.initialization(), 'presence stall: presence was never requested')

  game.tick(50, 1)
  assertEqual(#game.messages, 0, 'presence stall: reported too early')

  game.tick(1000, 0)
  assertEqual(#game.messages, 0, 'presence stall: paused time counted')

  game.tick(200, 1)
  assertEqual(#game.messages, 1, 'presence stall: reported once on screen')
  assertEqual(game.logged 'for cell presence', 1, 'presence stall: reported once in the log')
  assertEqual(game.logged 'Playlists loaded: 10', 1, 'presence stall: playlist count')
  assertEqual(game.logged 'playlists/test10.lua', 1, 'presence stall: last playlist file')

  game.answerPresence()
  game.tick(5)
  assert(game.trackChange(), 'presence stall: music did not recover')
end

local function testHealthyPlaybackIsQuiet()
  local game = bootCore()
  game.tick(PLAYLIST_COUNT + 1)
  game.answerPresence()
  game.tick(500, 1)
  assertEqual(#game.messages, 0, 'healthy playback: false stall report')
end

local function testStallWatchdog()
  package.loaded['scripts.s3.music.stallWatchdog'] = nil
  local stalledFor = require 'scripts.s3.music.stallWatchdog'

  local function run(seconds, stage, progress)
    local reports = 0
    for _ = 1, seconds do
      if stalledFor(1, stage, progress) then reports = reports + 1 end
    end
    return reports
  end

  for progress = 1, 10 do
    assertEqual(run(40, 'playlists', progress), 0, 'watchdog: slow progress is not a stall')
  end

  assertEqual(run(200, 'playlists', 10), 1, 'watchdog: a stuck loader is reported once')
  assertEqual(run(200, 'playlists', 11), 1, 'watchdog: a second stall is reported too')
  assertEqual(run(40, 'presence', 11), 0, 'watchdog: a new stage starts over')
  assertEqual(run(200, nil, nil), 0, 'watchdog: waiting on nothing is not a stall')
end

local function testVersionIsLoggedFirst()
  local game = bootCore()
  local version = require('scripts.s3.music.modInfo').version
  assertEqual(
    game.log[1],
    StrFormat('[ S3MAPHORE ]: Starting version %s', version),
    'version: first line logged'
  )
end

testVersionIsLoggedFirst()
testPresenceStall()
testHealthyPlaybackIsQuiet()
testStallWatchdog()

print 'S3maphore initialization tests passed'
