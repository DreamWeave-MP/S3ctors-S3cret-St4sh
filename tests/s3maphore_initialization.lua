---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_initialization%.lua$' or '.'

package.path = table.concat({
  StrFormat('%s/content/h3lp_yours3lf/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  StrFormat('%s/tests/?.lua', root),
  package.path,
}, ';')

local Core = require 'support.s3maphoreCore'
local bootCore, PLAYLIST_COUNT = Core.boot, Core.playlistCount

local function assertEqual(actual, expected, message)
  assert(
    actual == expected,
    StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual))
  )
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

---A frame loads as many playlists as it has time for, not one.
---@return nil
local function testLoadingFillsTheFrame()
  local game = bootCore { readCost = 0 }
  game.tick(1)
  assertEqual(game.logged '10 playlists loaded', 1, 'loading: a frame with time to spare loads all')
end

testVersionIsLoggedFirst()
testLoadingFillsTheFrame()
testPresenceStall()
testHealthyPlaybackIsQuiet()
testStallWatchdog()

print 'S3maphore initialization tests passed'
