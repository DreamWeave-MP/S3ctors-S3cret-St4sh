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

---A playlist that borrows every time needs no songs of its own.
---@return nil
local function testBorrowingEverySong()
  local only = [=[priority = 500, tracks = {},
    fallback = { playlistChance = %s, playlists = { %s } }]=]
  local quiet = [=[priority = PlaylistPriority.Never, interruptMode = INTERRUPT.Me,
    tracks = { %q, %q }]=]
  local files = {
    ['playlists/a.lua'] = Explore,
    ['playlists/b.lua'] = playlist(
      'Lender',
      StrFormat(quiet, 'music/lent.mp3', 'music/lent too.mp3')
    ),
    ['playlists/c.lua'] = playlist('Gone', StrFormat(quiet, 'music/gone.mp3', 'music/gone.mp3')),
    ['playlists/d.lua'] = playlist('Borrower', StrFormat(only, '1', [=['Gone', 'Circle']=])),
    ['playlists/e.lua'] = playlist(
      'Circle',
      [=[priority = 600, tracks = {},
        fallback = { playlistChance = 1, playlists = { 'Borrower', 'Lender' } }]=]
    ),
  }
  local missing = { ['music/gone.mp3'] = true }
  local game = boot { plays = true, missing = missing, playlists = files }
  game.start()
  assertEqual(
    listen(game, 3),
    'music/lent.mp3 music/lent too.mp3 music/lent.mp3 music/lent too.mp3',
    'every song is of the one that has some, however the others borrow from each other'
  )
  assertEqual(
    require('scripts.s3.music.musicManager').chosenPlaylist.id,
    'Borrower',
    'which it plays for the playlist that won'
  )

  -- Going back plays a borrowed song for the borrower, which then has to borrow another.
  require('scripts.s3.music.player').previous()
  game.tick(5)
  assertEqual(game.music.track, 'music/lent.mp3', 'going back to a borrowed song')
  game.endTrack()
  assert(game.music.track:find('music/lent', 1, true), 'and on from it')

  require('scripts.s3.music.musicManager').registeredPlaylists.Lender.active = false
  game.endTrack()
  assertEqual(game.music.track, nil, 'nothing is left to borrow')
  game.script.eventHandlers.S3maphoreStateChanged(1)
  game.tick(10)
  assertEqual(game.music.track, 'music/explore.mp3', 'so the next playlist plays')

  files['playlists/d.lua'] = playlist('Borrower', StrFormat(only, '0.9', [=['Lender']=]))
  files['playlists/e.lua'] = nil
  game = boot { plays = true, playlists = files }
  game.start()
  assertEqual(
    game.music.track,
    'music/explore.mp3',
    'one that only borrows now and then is silent without songs'
  )
end

---A playlist that borrows is still the one that plays.
---@return nil
local function testBorrowedSongIsLeftAlone()
  local switches = { other = false }
  package.loaded['test.switches'] = switches
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = playlist(
        'Lender',
        [[priority = 900, interruptMode = INTERRUPT.Never,
          tracks = { 'music/lent one.mp3', 'music/lent two.mp3' }]]
      ),
      ['playlists/b.lua'] = playlist(
        'Borrower',
        [[priority = 500, tracks = { 'music/own.mp3' },
          fallback = { playlistChance = 1, playlists = { 'Lender' } }]]
      ),
      ['playlists/c.lua'] = [[local switches = require 'test.switches'
        return { { id = 'Other', priority = 400, tracks = { 'music/other.mp3' },
          isValidCallback = function() return switches.other end } }]],
    },
  }
  local change
  local manager = require 'scripts.s3.music.musicManager'
  manager.addTrackChangedHandler(
    function(eventData)
      change = { playlistId = eventData.playlistId, source = eventData.sourcePlaylistId }
    end
  )
  game.start()
  assert(game.music.track:find('music/lent', 1, true), 'the song is borrowed')
  assertEqual(change.playlistId, 'Borrower', 'it plays for the playlist that won')
  assertEqual(change.source, 'Lender', 'and is known to come from another')

  -- Another playlist wins and loses again before anything could change.
  local played = #game.music.played
  switches.other = true
  game.script.eventHandlers.S3maphoreStateChanged(1)
  switches.other = false
  game.script.eventHandlers.S3maphoreStateChanged(1)
  game.tick(10)
  assertEqual(#game.music.played, played, 'a borrowed song is not cut off for its own playlist')

  switches.other = true
  game.script.eventHandlers.S3maphoreStateChanged(1)
  game.tick(10)
  assertEqual(game.music.track, 'music/other.mp3', 'whom it borrowed from does not protect it')
end

---@return nil
local function testMissingLenderIsReported()
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = playlist(
        'Borrower',
        [[priority = 500, tracks = { 'music/own.mp3' },
          fallback = { playlistChance = 1, playlists = { 'Nobody' } }]]
      ),
    },
  }
  game.start()
  assertEqual(game.music.track, 'music/own.mp3', 'the playlist still plays')

  local problems = require('scripts.s3.music.loadProblems').all()
  assertEqual(#problems, 1, 'a playlist that is not there is a problem')
  assertEqual(problems[1].file, 'playlists/a.lua', 'of the file that asks for it')
  assert(problems[1].reason:find('Nobody', 1, true), 'which is named')
end

---@return nil
local function testPlaylistsWithoutAFile()
  local function sourced(id, fields)
    local result = { id = id, isValidCallback = function() return true end }
    for key, value in next, fields do
      result[key] = value
    end
    return { origin = 'a book', owner = 'book:1', playlist = result }
  end
  local game = boot {
    plays = true,
    playlists = { ['playlists/a.lua'] = Explore },
    modules = {
      ['scripts.s3.music.playlistSources'] = {
        {
          name = 'books',
          playlists = function()
            return {
              sourced('Explore', { priority = 1, tracks = { 'music/wrong.mp3' } }),
              sourced('Broken', {}),
              sourced('Written', { priority = 500, tracks = { 'music/written.mp3' } }),
            }
          end,
        },
        { name = 'nothing', playlists = function() error 'cannot be read' end },
      },
    },
  }
  game.start()
  assertEqual(game.music.track, 'music/written.mp3', 'it plays like any other')

  local manager = require 'scripts.s3.music.musicManager'
  assertEqual(
    manager.registeredPlaylists.Explore.tracks[1],
    'music/explore.mp3',
    'a file comes before what has no file'
  )
  local origins = {}
  for _, problem in next, require('scripts.s3.music.loadProblems').all() do
    origins[#origins + 1] = problem.file
  end
  assertEqual(table.concat(origins, ', '), 'a book, nothing', 'problems name where it is from')
end

---@return nil
local function testEveryHourCounts()
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = Explore,
      ['playlists/b.lua'] = [=[return { { id = 'Night', priority = 400,
        tracks = { 'music/night.mp3' },
        isValidCallback = function() return require('openmw.core').getGameTime() >= 20 * 3600 end } }]=],
    },
  }
  game.clock.hour = 19
  game.start()
  game.tick(10)
  assertEqual(game.music.track, 'music/explore.mp3', 'not yet')
  game.clock.hour = 20
  game.tick(10)
  assertEqual(game.music.track, 'music/night.mp3', 'also at an hour that ends no part of the day')
end

---@return nil
local function testStateWatchers()
  local switches = { near = false }
  package.loaded['test.switches'] = switches
  local flag
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = Explore,
      ['playlists/b.lua'] = [[local switches = require 'test.switches'
        return { { id = 'Near', priority = 400, tracks = { 'music/near.mp3' },
          isValidCallback = function() return switches.near end } }]],
    },
    modules = {
      ['scripts.s3.music.stateWatchers'] = {
        {
          update = function()
            local result = flag
            flag = nil
            return result
          end,
        },
      },
    },
  }
  game.start()
  switches.near = true
  game.tick(10)
  assertEqual(game.music.track, 'music/explore.mp3', 'nothing said that something changed')
  flag = 16
  game.tick(10)
  assertEqual(game.music.track, 'music/near.mp3', 'the playlists are asked again')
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

---@param id string
---@param enabled boolean
---@param playlistId string
---@return table
local function setFile(id, enabled, playlistId)
  return {
    set = { id = id, title = id, enabled = enabled },
    playlists = { [playlistId] = playlistId },
  }
end

---@param saved? table
---@return table game
local function bootWithSet(saved)
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = Explore,
      ['playlists/b.lua'] = playlist('Extra', [[priority = 500, tracks = { 'music/extra.mp3' }]]),
    },
    yaml = { ['playlists/b.yaml'] = setFile('extras', false, 'Extra') },
  }
  if saved then game.script.engineHandlers.onLoad(saved) end
  game.start()
  return game
end

---A set that is off stays silent, and is remembered.
---@return nil
local function testSetSwitches()
  local game = bootWithSet()
  assertEqual(listen(game, 1), 'music/explore.mp3 music/explore.mp3', 'a set that is off')
  assertEqual(#game.messages, 0, 'which it does not go on about')

  local Sets = require 'scripts.s3.music.playlistSets'
  Sets.switch('extras', true)
  assertEqual(
    listen(game, 1),
    'music/explore.mp3 music/explore.mp3 music/extra.mp3',
    'a set that was switched on'
  )

  local saved = game.script.engineHandlers.onSave()
  game = bootWithSet(saved)
  assertEqual(game.music.played[1], 'music/extra.mp3', 'the switch is in the save')

  require('scripts.s3.music.playlistSets').switch('extras', false)
  game.tick(20)
  assertEqual(
    table.concat(game.music.played, ' '),
    'music/extra.mp3 music/explore.mp3',
    'switching a set off ends its song'
  )
end

---A file with a mistake in it is skipped, and the rest plays.
---@return nil
local function testBrokenFilesAreSkipped()
  local game = boot {
    plays = true,
    playlists = {
      ['playlists/a.lua'] = Explore,
      ['playlists/b.lua'] = 'return {\n  { id = \n}',
      ['playlists/c.lua'] = 'return { }, nil + 1',
      ['playlists/d.lua'] = 'return 7',
      ['playlists/e.lua'] = [[return {
        { id = 'Broken' },
        { id = 'Fine', priority = 500, tracks = { 'music/fine.mp3' },
          isValidCallback = function() return true end },
      }]],
    },
    yaml = { ['playlists/f.yaml'] = { playlists = 'nothing' } },
  }
  game.start()
  assertEqual(game.music.played[1], 'music/fine.mp3', 'what is not broken still plays')

  local problems = require('scripts.s3.music.loadProblems').all()
  local files = {}
  for index = 1, #problems do
    files[index] = problems[index].file
    assert(problems[index].reason ~= '', 'every problem has a reason')
  end
  assertEqual(
    table.concat(files, ' '),
    'playlists/b.lua playlists/c.lua playlists/d.lua playlists/e.lua playlists/f.yaml',
    'one problem for each broken file'
  )
  assert(problems[1].reason:find 'near line %d', 'a mistake in the writing names its line')
  assert(problems[4].reason:find('"Broken"', 1, true), 'a playlist that cannot be used is named')
  assertEqual(#game.messages, 1, 'one message on screen for all of them')
end

---@return nil
local function testKeys()
  local picking, toggled, visible = false, 0, false
  local game = boot {
    plays = true,
    playlists = { ['playlists/a.lua'] = Explore },
    modules = {
      ['scripts.s3.music.playlistEditor'] = {
        init = function() end,
        isPickingKey = function() return picking end,
        isVisible = function() return visible end,
        refresh = function() end,
        toggle = function() toggled = toggled + 1 end,
        update = function() end,
      },
    },
  }
  game.start()

  game.triggers.S3maphoreOpenPlaylists()
  assertEqual(toggled, 1, 'the trigger opens the window')

  game.sections.OMWInputBindings['S3maphoreOpenPlaylists.keyboard'] =
    { device = 'keyboard', button = 97, type = 'trigger', key = 'S3maphoreOpenPlaylists' }
  visible, game.held[97] = true, true
  game.triggers.S3maphoreOpenPlaylists()
  assertEqual(toggled, 1, 'a letter typed in the window does not close it')

  game.held[97], picking = nil, true
  game.triggers.S3maphoreOpenPlaylists()
  assertEqual(toggled, 1, 'nor does a key that is pressed to be picked')
  picking = false

  game.triggers.S3maphoreSkipSong()
  game.tick(20)
  assertEqual(#game.music.played, 2, 'the trigger skips a song')

  game.held.shift = true
  game.triggers.S3maphoreSkipSong()
  assertEqual(game.settings.MusicEnabled, false, 'with Shift it switches music off')
end

local Three = playlist(
  'Explore',
  [[priority = PlaylistPriority.Explore,
    tracks = { 'music/one.mp3', 'music/two.mp3', 'music/three.mp3' }]]
)

---@return nil
local function testGoingBack()
  local game = boot { plays = true, playlists = { ['playlists/a.lua'] = Three } }
  game.start()
  local Player = require 'scripts.s3.music.player'
  assertEqual(Player.hasPrevious(), false, 'there is nothing before the first song')

  game.endTrack()
  assertEqual(game.music.track, 'music/two.mp3', 'the second song plays')
  game.triggers.S3maphorePreviousSong()
  game.tick(10)
  assertEqual(game.music.track, 'music/one.mp3', 'Previous goes back to the first')
  assertEqual(Player.hasPrevious(), false, 'and there is nothing before it')

  game.triggers.S3maphoreSkipSong()
  game.tick(10)
  assertEqual(game.music.track, 'music/two.mp3', 'the next one is the one it came back from')
  game.triggers.S3maphoreSkipSong()
  game.tick(10)
  assertEqual(game.music.track, 'music/three.mp3', 'and then the playlist goes on')
end

---@return nil
local function testListening()
  local game = boot {
    plays = true,
    missing = { ['music/gone.mp3'] = true },
    playlists = { ['playlists/a.lua'] = Three },
  }
  game.start()
  local Player = require 'scripts.s3.music.player'

  assertEqual(Player.listen { 'music/gone.mp3' }, false, 'a song that is gone cannot be played')
  assertEqual(game.music.track, 'music/one.mp3', 'so the music goes on')

  assert(Player.listen({ 'music/a.mp3', 'music/gone.mp3', 'music/b.mp3' }, 1, 'Other'))
  game.tick(10)
  assertEqual(game.music.track, 'music/a.mp3', 'what is listened to plays at once')
  game.script.eventHandlers.S3maphoreWeatherChanged 'rain'
  game.tick(10)
  assertEqual(game.music.track, 'music/a.mp3', 'whatever the playlists want')

  game.endTrack()
  assertEqual(game.music.track, 'music/b.mp3', 'then the next song that is there')
  Player.previous()
  assertEqual(game.music.track, 'music/a.mp3', 'and back')
  game.triggers.S3maphoreSkipSong()
  game.tick(10)
  assertEqual(game.music.track, 'music/b.mp3', 'the key goes on to the next')

  game.endTrack()
  game.tick(10)
  assertEqual(Player.isListening(), false, 'after the last it is over')
  assertEqual(game.music.track, 'music/two.mp3', 'and the playlist goes on')

  Player.listen { 'music/a.mp3' }
  game.tick(10)
  Player.stop()
  game.tick(10)
  assertEqual(game.music.track, 'music/three.mp3', 'stopping brings the playlist back too')

  Player.listen { 'music/a.mp3' }
  game.script.interface.playSpecialTrack 'music/special.mp3'
  game.tick(10)
  assertEqual(game.music.track, 'music/special.mp3', 'an event comes before listening')
  assertEqual(Player.isListening(), false, 'and ends it')
end

testGoingBack()
testListening()
testSetSwitches()
testBrokenFilesAreSkipped()
testKeys()
testOneTrackThenOff()
testWithoutRepeating()
testShuffleNeverRepeats()
testSkipGoesOverSilence()
testBorrowing()
testBorrowingEverySong()
testBorrowedSongIsLeftAlone()
testMissingLenderIsReported()
testPlaylistsWithoutAFile()
testEveryHourCounts()
testStateWatchers()
testBannerNamesEverything()
testMusicFolderIsImplied()
testMusicFilesOnly()

print 'S3maphore playback tests passed'
