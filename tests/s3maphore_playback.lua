---@omw-context none

---Which playlist plays, which track, and when it stops.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_playback%.lua$' or '.'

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

---A playlist file with one playlist that always matches.
---@param id string
---@param fields string
---@return string
local function playlist(id, fields)
  return StrFormat(
    [[return { { id = %q, isValidCallback = function() return true end, %s } }]],
    id,
    fields
  )
end

local Explore =
  playlist('Explore', [[priority = PlaylistPriority.Explore, tracks = { 'music/explore.mp3' }]])

---@param game table
---@param tracks integer
---@return string
local function listen(game, tracks)
  for _ = 1, tracks do
    game.endTrack()
  end
  return table.concat(game.music.played, ' ')
end

---@return nil
local function testOneTrackThenOff()
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = Explore,
      ['playlists/b.lua'] = playlist(
        'Cue',
        [[priority = 500, playOneTrack = true, tracks = { 'music/one.mp3', 'music/two.mp3' }]]
      ),
    },
  }
  game.start()
  assertEqual(
    listen(game, 2),
    'music/one.mp3 music/explore.mp3 music/explore.mp3',
    'one track, then the playlist is off'
  )
end

---@return nil
local function testWithoutRepeating()
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = Explore,
      ['playlists/b.lua'] = playlist(
        'Twice',
        [[priority = 500, cycleTracks = false, tracks = { 'music/one.mp3', 'music/two.mp3' }]]
      ),
    },
  }
  game.start()
  assertEqual(
    listen(game, 3),
    'music/one.mp3 music/two.mp3 music/explore.mp3 music/explore.mp3',
    'every track plays, the last one too'
  )
end

---A shuffled playlist never plays a song twice in a row, not even when it starts over.
---@return nil
local function testShuffleNeverRepeats()
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = playlist(
        'Shuffled',
        [[priority = 900, randomize = true,
          tracks = { 'music/a.mp3', 'music/b.mp3', 'music/c.mp3' }]]
      ),
    },
  }
  game.start()
  listen(game, 200)
  local played = game.music.played
  for index = 2, #played do
    assert(played[index] ~= played[index - 1], 'the same song twice in a row')
  end
end

---@return nil
local function testSkipGoesOverSilence()
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = playlist(
        'Quiet',
        [[priority = 900, tracks = { 'music/a.mp3' },
          silenceBetweenTracks = { min = 60, max = 60, chance = 1 }]]
      ),
    },
  }
  game.start()
  local silence = require 'scripts.s3.music.silenceManager'
  silence.time = 60

  game.endTrack()
  assertEqual(#game.music.played, 1, 'a track that ends is followed by the silence')
  game.script.eventHandlers.S3maphoreSkipTrack()
  game.tick(5)
  assertEqual(#game.music.played, 2, 'skipping ends the silence')

  silence.time = 60
  game.script.eventHandlers.S3maphoreSkipTrack()
  game.tick(5)
  assertEqual(#game.music.played, 3, 'and skipping a track goes straight to the next')
end

---@return nil
local function testBorrowing()
  local borrower = [[priority = 500, tracks = { 'music/own.mp3' },
    fallback = { playlistChance = 1, playlists = { %q } }]]
  local game = boot {
    plays = true,
    missing = { ['music/gone.mp3'] = true },
    playlists = {
      ['playlists/a.lua'] = playlist(
        'Empty',
        [[priority = 900, active = true, tracks = { 'music/gone.mp3' }]]
      ),
      ['playlists/b.lua'] = playlist('Borrower', StrFormat(borrower, 'Empty')),
    },
  }
  game.start()
  local manager = require 'scripts.s3.music.musicManager'
  manager.registeredPlaylists.Empty.active = true
  assertEqual(listen(game, 1), 'music/own.mp3 music/own.mp3', 'an empty playlist lends nothing')

  manager.registeredPlaylists.Borrower.fallback.playlists[1] = 'Not there'
  assertEqual(#listen(game, 1) > 0, true, 'nor does one that is missing')
end

---@return nil
local function testBannerNamesEverything()
  local banner = { layout = { props = {}, content = { { props = {} } } }, update = function() end }
  local game = boot {
    plays = true,
    settings = { BannerEnabled = true },
    modules = { ['scripts.s3.music.banner'] = banner },
    playlists = {
      ['playlists/a.lua'] = playlist(
        'My Balmora',
        [[priority = 300, tracks = { 'music/mine/Rainy Walk.v2.mp3' }]]
      ),
    },
  }
  game.start()
  assertEqual(banner.layout.props.visible, true, 'shown without metadata')
  assertEqual(
    banner.layout.content[1].props.text,
    'My Balmora\n\nRainy Walk.v2',
    'by the playlist and the file'
  )

  game.script.eventHandlers.S3maphoreSpecialTrack { trackPath = 'music/special/death.mp3' }
  game.tick(2)
  assertEqual(
    banner.layout.content[1].props.text,
    'Special\n\ndeath',
    'a special track is named, not the one before it'
  )
end

---@return nil
local function testMusicFolderIsImplied()
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = playlist(
        'Mixed',
        [[priority = 900, tracks = { 'mine/a.mp3', 'Music/mine/b.mp3' },
          fallback = { tracks = { 'mine/c.mp3', 'music/mine/d.mp3' } }]]
      ),
    },
  }
  game.start()
  assertEqual(
    listen(game, 3),
    'music/mine/a.mp3 Music/mine/b.mp3 music/mine/c.mp3 music/mine/d.mp3',
    'music/ is added once, where it is missing'
  )
end

---@return nil
local function testMusicFilesOnly()
  local util = require 'scripts.s3.music.util'
  assertEqual(util.isTrack 'music/a/b.MP3', true, 'capital extension')
  assertEqual(util.isTrack 'music/a/b.opus', true, 'opus')
  assertEqual(util.isTrack 'music/a/cover.jpg', false, 'a cover image')
  assertEqual(util.isTrack 'music/a/.gitkeep', false, 'a placeholder')
end

testOneTrackThenOff()
testWithoutRepeating()
testShuffleNeverRepeats()
testSkipGoesOverSilence()
testBorrowing()
testBannerNamesEverything()
testMusicFolderIsImplied()
testMusicFilesOnly()

print 'S3maphore playback tests passed'
