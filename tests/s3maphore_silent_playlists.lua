---@omw-context none

---A playlist that keeps the music quiet on purpose, and everything that has to know about it.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_silent_playlists%.lua$' or '.'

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

local Explore = [[return { { id = 'Explore', priority = PlaylistPriority.Explore,
  tracks = { 'music/one.mp3', 'music/two.mp3', 'music/three.mp3' },
  isValidCallback = function() return true end } }]]

local Quiet = [[return { { id = 'Quiet', priority = 500, silent = true, fadeOut = 4,
  condition = When.cellHasWater() } }]]

---@param playlists? table<string, string>
---@param options? table
local function start(playlists, options)
  options = options or {}
  options.plays = true
  options.playlists = playlists or { ['playlists/a.lua'] = Explore, ['playlists/b.lua'] = Quiet }

  -- The fade a silence asks for, which the usual stand-in does not keep.
  local fades = {}
  local game = boot(options)
  local ambient = package.loaded['openmw.ambient']
  game.fades = fades
  game.ambient = ambient
  game.state = require 'scripts.s3.music.playlistState'
  game.manager = require 'scripts.s3.music.musicManager'
  game.player = require 'scripts.s3.music.player'
  game.start()

  ---@param is boolean
  function game.water(is)
    game.state.cellHasWater = is
    game.script.eventHandlers.S3maphoreStateChanged(1)
    game.tick(10)
  end
  return game
end

---@return nil
local function testSilenceHolds()
  local game = start()
  assertEqual(game.music.track, 'music/one.mp3', 'the score plays')

  local stops, stopped = {}, game.script.eventHandlers.S3maphoreMusicStopped
  game.script.eventHandlers.S3maphoreMusicStopped = function(data)
    stops[#stops + 1] = data.reason
    stopped(data)
  end
  game.water(true)
  assertEqual(game.music.track, nil, 'the song ends')
  assertEqual(game.manager.getCurrentTrack(), nil, 'and is no longer the current one')
  assertEqual(game.manager.getCurrentPlaylist().id, 'Quiet', 'the silent playlist won')

  game.tick(5000)
  assertEqual(#game.music.played, 1, 'nothing starts for as long as it wins')
  assertEqual(table.concat(stops, ' '), 'SLNC', 'which others are told once')
  assertEqual(game.logged 'No music can play', 0, 'which is not taken for a stall')

  game.water(false)
  assertEqual(game.music.track, 'music/two.mp3', 'the score goes on at once')
end

---@return nil
local function testFadesOut()
  local faded
  local game = start(nil, {
    modules = {
      ['openmw.ambient'] = (function()
        local track
        return {
          isMusicPlaying = function() return track ~= nil end,
          stopMusic = function() track = nil end,
          streamMusic = function(path, params)
            -- What plays goes on until the fade is over.
            if path == '' then
              faded = params.fadeOut
            else
              track = path
            end
          end,
          finish = function() track = nil end,
          playing = function() return track end,
        }
      end)(),
    },
  })
  game.water(true)
  assertEqual(faded, 4, 'the song fades for as long as the playlist says')
  assertEqual(game.ambient.playing(), 'music/one.mp3', 'and is not cut off')
  faded = nil
  game.tick(100)
  assertEqual(faded, nil, 'the fade is asked for once')
  assertEqual(game.player.keptQuietBy(), 'Quiet', 'the player already shows the silence')

  game.ambient.finish()
  game.tick(100)
  assertEqual(game.ambient.playing(), nil, 'then it stays quiet')
end

---@return nil
local function testSilenceBetweenSongs()
  local game = start()
  local silence = require 'scripts.s3.music.silenceManager'
  game.water(true)
  assertEqual(silence.time, 0, 'no silence between songs is left over')
  assertEqual(game.player.quietFor(), 0, 'so nothing counts down')
  game.water(false)
  assert(game.music.track, 'and nothing delays the song after it')
end

---@return nil
local function testPlayerButtons()
  local game = start()
  game.endTrack()
  assertEqual(game.player.hasPrevious(), true, 'there is a song to go back to')
  assertEqual(game.player.keptQuietBy(), nil, 'nothing keeps quiet yet')

  game.water(true)
  assertEqual(game.player.keptQuietBy(), 'Quiet', 'the player can say why nothing plays')
  assertEqual(game.player.hasNext(), false, 'there is no next song')
  assertEqual(game.player.hasPrevious(), false, 'nor a previous one')
  game.triggers.S3maphoreSkipSong()
  game.triggers.S3maphorePreviousSong()
  game.tick(10)
  assertEqual(#game.music.played, 2, 'and the keys start nothing')

  -- Not even when there is one to go forward to.
  game.water(false)
  game.triggers.S3maphorePreviousSong()
  game.tick(10)
  game.water(true)
  local played = #game.music.played
  game.script.eventHandlers.S3maphoreSkipTrack()
  game.tick(10)
  assertEqual(#game.music.played, played, 'nor go on from an older song')

  assert(game.player.listen { 'music/chosen.mp3' })
  game.tick(10)
  assertEqual(game.music.track, 'music/chosen.mp3', 'a song can still be listened to')
  assertEqual(game.player.keptQuietBy(), nil, 'and then it is not quiet')
  game.endTrack()
  assertEqual(game.music.track, nil, 'after it the silence is back')
end

---@return nil
local function testOneTrackAndSpecials()
  local game = start {
    ['playlists/a.lua'] = Explore,
    ['playlists/b.lua'] = Quiet,
    ['playlists/c.lua'] = [[return { { id = 'Cue', priority = 40, playOneTrack = true,
      interruptMode = INTERRUPT.Me, tracks = { 'music/cue.mp3' },
      condition = When.cellIsWilderness() } }]],
  }
  game.water(true)
  game.state.cellIsWilderness = true
  game.water(true)
  assertEqual(game.music.track, 'music/cue.mp3', 'more important music plays over it')
  game.endTrack()
  assertEqual(game.music.track, nil, 'and once that is off, it is quiet again')

  game.script.interface.playSpecialTrack 'music/special.mp3'
  game.tick(10)
  assertEqual(game.music.track, 'music/special.mp3', 'so do events')
  game.endTrack()
  assertEqual(game.music.track, nil, 'and then it is quiet again')
end

---A silent playlist that gives way has the song before it finish first.
---@return nil
local function testWaitsForASongThatMustFinish()
  local game = start {
    ['playlists/a.lua'] = [[return { { id = 'Explore', priority = PlaylistPriority.Explore,
      interruptMode = INTERRUPT.Never, tracks = { 'music/one.mp3' },
      isValidCallback = function() return true end } }]],
    ['playlists/b.lua'] = Quiet,
  }
  game.water(true)
  assertEqual(game.music.track, 'music/one.mp3', 'the song goes on')
  assertEqual(game.player.keptQuietBy(), nil, 'and nothing is said about silence')
  game.endTrack()
  assertEqual(game.music.track, nil, 'then it is quiet')
end

---@return nil
local function testDefinition()
  local game = start {
    ['playlists/a.lua'] = Explore,
    ['playlists/b.lua'] = [[return {
      { id = 'Wrong', priority = 500, silent = 'yes', condition = When.cellHasWater() },
      { id = 'Has songs', priority = 400, silent = true, tracks = { 'music/kept.mp3' },
        condition = When.cellHasWater() },
      { id = 'Borrower', priority = 600, tracks = { 'music/own.mp3' },
        fallback = { playlistChance = 1, playlists = { 'Has songs' } },
        condition = When.cellIsWilderness() },
    }]],
  }
  local problems = require('scripts.s3.music.loadProblems').all()
  assertEqual(#problems, 1, 'only what is wrong is reported')
  assert(problems[1].detail:find('silent', 1, true), 'by the field it is about')

  local playlists = game.manager.registeredPlaylists
  assertEqual(playlists.Explore.silent, false, 'a playlist plays unless it says otherwise')
  assertEqual(playlists['Has songs'].active, true, 'a silent one is on')
  assertEqual(playlists['Has songs'].tracks[1], 'music/kept.mp3', 'and keeps its songs')

  game.state.cellIsWilderness = true
  game.water(false)
  assertEqual(game.music.track, 'music/own.mp3', 'but lends none of them')
  game.water(true)
  assertEqual(game.music.track, nil, 'nor plays them')
end

---What the playlist window reads, writes and says.
---@return nil
local function testEditing()
  local game = start()
  local catalog = require 'scripts.s3.music.playlistCatalog'

  assertEqual(catalog.sections().Explore[2].id, 'Quiet', 'it is listed')
  assertEqual(catalog.sections().Explore[2].status, '', 'without a word about missing music')

  local draft = catalog.draft 'Quiet'
  assertEqual(draft.properties.silent, true, 'the window can read it')
  assertEqual(catalog.delta('Quiet', draft), nil, 'and opening it changes nothing')

  local text = require 'scripts.s3.music.playlistExport'('Quiet', draft, catalog.source 'Quiet')
  assert(text:find('silent = true', 1, true), 'it is shared along')

  local entry = catalog.draft 'Explore'
  entry.properties.silent = true
  catalog.commit('Explore', catalog.delta('Explore', entry) --[[@as table]])
  game.script.eventHandlers.S3maphoreCatalogChanged()
  game.tick(10)
  assertEqual(game.music.track, nil, 'a playlist that is made silent stops')
  catalog.delete 'Explore'
  game.script.eventHandlers.S3maphoreCatalogChanged()
  game.tick(10)
  assert(game.music.track, 'and plays again when that is undone')
end

---The sentence under the name of the open playlist.
---@return nil
local function testExplanation()
  local game = start()
  local RightNow = require 'scripts.s3.music.playlistEditor.rightNow'
  local Status = require 'scripts.s3.music.playlistEditor.status'
  local catalog = require 'scripts.s3.music.playlistCatalog'
  local conditions = require 'scripts.s3.music.playlistConditions'
  local draft = catalog.draft 'Quiet'
  local session = {
    condition = function() return conditions.deserialize(draft.condition) end,
    dirty = function() return false end,
    id = 'Quiet',
    saved = draft,
    working = draft,
  }
  assertEqual(Status.whyNever(session), nil, 'it needs no songs to play')

  local state, reason = RightNow.describe(session)
  assertEqual(state, 'Idle', 'it does not play yet')
  assertEqual(reason, 'There is no water in this place.', 'for its rule')

  game.water(true)
  state, reason = RightNow.describe(session)
  assertEqual(state, 'Playing', 'then it does')
  assertEqual(reason, 'It keeps the music quiet.', 'by keeping quiet')
end

testExplanation()
testSilenceHolds()
testFadesOut()
testSilenceBetweenSongs()
testPlayerButtons()
testOneTrackAndSpecials()
testWaitsForASongThatMustFinish()
testDefinition()
testEditing()

print 'S3maphore silent playlist tests passed'
