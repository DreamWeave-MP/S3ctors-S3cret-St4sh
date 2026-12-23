---@omw-context none

---Music the player gives to a place while standing in it, from picking it to a saved game.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_music_here%.lua$' or '.'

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

local Playlists = {
  ['playlists/explore.lua'] = [[return {
    { id = 'Explore', priority = 1000, tracks = { 'music/explore.mp3' }, condition = When.all {} },
    { id = 'Tavern', priority = 500, tracks = { 'music/tavern.mp3' },
      condition = When.cellNameExact { 'nowhere' } },
  }]],
}
local Music = { 'music/mine/day/one.mp3', 'music/mine/two.mp3', 'music/town/bells.mp3' }

---@param options? table
---@return table game
local function start(options)
  options = options or {}
  options.plays, options.rules = true, true
  options.playlists = options.playlists or Playlists
  options.settings = { ForceFinishTrack = false }
  options.music = Music
  local game = boot(options)
  game.script.engineHandlers.onLoad(options.saved)
  game.start()
  return game
end

---@param game table
---@param cell table
---@param x number
---@param placements? table[]
---@return nil
local function goTo(game, cell, x, placements)
  local gameSelf = require 'openmw.self' --[[@as table]]
  cell.name, cell.hasTag = cell.name or '', function() return false end
  gameSelf.cell, gameSelf.position = cell, { x = x, y = 0, z = 0 }
  game.script.eventHandlers.S3LFCellChanged 'before'
  game.tick(4)
  require('scripts.s3.music.placements').set(placements or {})
  local request = game.globalEvents[#game.globalEvents]
  game.script.eventHandlers.S3maphoreCellPresenceUpdated {
    cellId = cell.id,
    generation = request.data[3],
  }
  game.tick(12)
end

---@param game table
---@param x number
---@return nil
local function walkTo(game, x)
  require('openmw.self').position = { x = x, y = 0, z = 0 }
  game.tick(30)
end

---@return table
local function outdoors()
  return { gridX = 0, gridY = 0, id = 'square 0, 0', isExterior = true, name = 'Seyda Neen' }
end

---@return string
local function playing() return require('scripts.s3.music.musicManager').currentPlaylist.id end

---@return S3maphorePlaylistEditorSession
local function newSession()
  return require 'scripts.s3.music.playlistEditor.session'(
    require 'scripts.s3.music.playlistCatalog',
    require('scripts.s3.music.musicManager').playlistMetadata
  )
end

---@param label string
---@return S3maphoreMusicChoice
local function choice(label)
  local all = require('scripts.s3.music.musicHere').music()
  for index = 1, #all do
    if all[index].label == label then return all[index] end
  end
  error(StrFormat('there is no %s to pick', label))
end

---@param kind string
---@param isNew? boolean
---@return S3maphorePlaceAnswer
local function answer(kind, isNew)
  local all = require('scripts.s3.music.musicHere').answers()
  for index = 1, #all do
    if all[index].kind == kind and (not isNew or not all[index].spot) then return all[index] end
  end
  error(StrFormat('there is no %s here', kind))
end

---From standing somewhere to a saved game and back.
---@return nil
local function testASpot()
  local game = start()
  local here, spots = require 'scripts.s3.music.musicHere', require 'scripts.s3.music.musicSpots'
  local session = newSession()
  goTo(game, outdoors(), 1000)
  assertEqual(playing(), 'Explore', 'nothing is special here')

  assertEqual(here.pick(session, answer 'spot', choice 'Tavern', 1024), nil, 'it can be picked')
  game.tick(12)
  assertEqual(game.music.track, 'music/tavern.mp3', 'and plays at once, borrowed')
  local id = session.id
  assertEqual(id, 'Seyda Neen', 'it is called what the place is')

  walkTo(game, 2200)
  assertEqual(game.music.track, 'music/explore.mp3', 'as far as it reaches')
  spots.reach(spots.own()[1].id, 2048)
  game.tick(30)
  assertEqual(game.music.track, 'music/tavern.mp3', 'which can be changed while it is heard')

  assertEqual(here.pick(session, answer 'spot', choice 'mine/', 1024), nil, 'a folder will do')
  game.tick(12)
  assertEqual(game.music.track, 'music/mine/two.mp3', 'with the songs right in it')
  assertEqual(#spots.own(), 1, 'for the same spot')

  local saved = game.script.engineHandlers.onSave()
  game = start { saved = saved }
  goTo(game, outdoors(), 1000)
  assertEqual(game.music.track, 'music/mine/two.mp3', 'a saved game has it')
  goTo(game, { id = 'a cellar', isExterior = false, name = 'A Cellar' }, 1000)
  assertEqual(playing(), 'Explore', 'at that place only')

  goTo(game, outdoors(), 1000)
  here, spots = require 'scripts.s3.music.musicHere', require 'scripts.s3.music.musicSpots'
  here.remove(newSession(), answer 'spot')
  game.tick(12)
  assertEqual(#spots.own(), 0, 'it can be removed')
  assertEqual(game.music.track, 'music/explore.mp3', 'and is not heard any more')
end

---Two spots, one in the other, and one with music for the night.
---@return nil
local function testSpotsInSpots()
  local game = start()
  local here, session = require 'scripts.s3.music.musicHere', newSession()
  local When = require 'scripts.s3.music.playlistConditions.when'
  game.clock.hour = 12
  goTo(game, outdoors(), 0)
  here.pick(session, answer 'spot', choice 'Tavern', 4096)
  here.pick(session, answer('spot', true), choice 'mine/', 512)
  game.tick(12)
  assertEqual(session.id, 'Seyda Neen 2', 'the second has a name of its own')
  assertEqual(game.music.track, 'music/mine/two.mp3', 'the smaller one is what counts')
  walkTo(game, 1000)
  assertEqual(game.music.track, 'music/tavern.mp3', 'and around it the larger')

  -- The larger one is for the night from now on, and gets something else for the rest of the time.
  session.open 'Seyda Neen'
  session.setCondition(When.all { When.musicMarker { 'seyda neen' }, When.timeOfDay(20, 6) })
  assert(session.save(), 'it can have more rules')
  here.pick(session, answer 'spot', choice 'town/', 512)
  game.tick(12)
  assertEqual(game.music.track, 'music/town/bells.mp3', 'the day has its own')
  game.clock.hour = 22
  game.tick(12)
  walkTo(game, 1000)
  game.script.eventHandlers.S3maphoreSkipTrack()
  game.tick(12)
  assertEqual(game.music.track, 'music/tavern.mp3', 'and the night still comes first')
end

---The player's word counts for more than a marker that is there already.
---@return nil
local function testOverAMarker()
  local game = start {
    activators = { { id = 's3m_marker_small_town', name = 'Town' } },
  }
  local here, session = require 'scripts.s3.music.musicHere', newSession()
  local marker = { id = '1', recordId = 's3m_marker_small_town', scale = 1, x = 0, y = 0, z = 0 }
  goTo(game, outdoors(), 0, { marker })
  assertEqual(game.music.track, 'music/town/bells.mp3', 'the marker plays')

  here.pick(session, answer 'marker', choice 'Tavern', 512)
  game.tick(12)
  assertEqual(game.music.track, 'music/tavern.mp3', 'the marker can have other music')
  here.remove(session, answer 'marker')
  game.tick(12)
  assertEqual(game.music.track, 'music/town/bells.mp3', 'until that is removed')

  here.pick(session, answer 'spot', choice 'Tavern', 512)
  game.tick(12)
  assertEqual(game.music.track, 'music/tavern.mp3', 'and so can a spot in its reach')
  walkTo(game, 800)
  assertEqual(game.music.track, 'music/town/bells.mp3', 'which ends where it ends')
end

---A shared spot goes where the other player's is, and never in the place of one that is there.
---@return nil
local function testSharing()
  local game = start()
  local here, session = require 'scripts.s3.music.musicHere', newSession()
  goTo(game, outdoors(), 0)
  here.pick(session, answer 'spot', choice 'Tavern', 1024)
  local shared = assert(session.export())
  assertEqual(session.export(true), nil, 'a book has no place for it')

  game = start()
  here, session = require 'scripts.s3.music.musicHere', newSession()
  goTo(game, outdoors(), 5000)
  here.pick(session, answer 'spot', choice 'mine/', 1024)
  assertEqual(session.paste(shared), nil, 'someone else can paste it')
  assert(session.save(), 'and keep it')
  game.tick(12)
  assertEqual(#require('scripts.s3.music.musicSpots').own(), 2, 'beside their own')
  assertEqual(game.music.track, 'music/mine/two.mp3', 'which stays as it is')
  walkTo(game, 0)
  assertEqual(game.music.track, 'music/tavern.mp3', 'the other is where it was made')

  -- As a file it needs no pasting. Its names and credits are not what this is about.
  shared = shared:gsub('%-%-%[==%[.*', '')
  game = start {
    playlists = {
      ['playlists/a.lua'] = shared,
      ['playlists/explore.lua'] = Playlists['playlists/explore.lua'],
    },
  }
  goTo(game, outdoors(), 0)
  assertEqual(game.music.track, 'music/tavern.mp3', 'a playlist file brings its spot along')
  assertEqual(#require('scripts.s3.music.loadProblems').all(), 0, 'with nothing wrong')
end

---A spot is gone with the last playlist that asks for it.
---@return nil
local function testTidying()
  local game = start()
  local here, session = require 'scripts.s3.music.musicHere', newSession()
  goTo(game, outdoors(), 0)
  here.pick(session, answer 'spot', choice 'Tavern', 1024)
  game.tick(4)
  assertEqual(#require('scripts.s3.music.musicSpots').own(), 1, 'it is kept')
  session.revert()
  game.tick(4)
  assertEqual(#require('scripts.s3.music.musicSpots').own(), 0, 'for as long as it is asked for')
end

testASpot()
testSpotsInSpots()
testOverAMarker()
testSharing()
testTidying()

print 'S3maphore music here tests passed'
