---@omw-context none

---The music follows the global variables of MWScript: from the script that sets one, over the global
---script that sees it, to the song that plays.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_global_variables%.lua$' or '.'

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

-- The rules as they are shipped, asking the state of whichever game was started last.
local function noStat() end
package.loaded['openmw.interfaces'] = {}
package.loaded['openmw.core'] = { magic = { EFFECT_TYPE = {} } }
package.loaded['openmw.nearby'] = { actors = {} }
package.loaded['openmw.self'] = {
  type = { quests = function() return {} end, stats = { level = noStat } },
}
package.loaded['openmw.types'] = {
  Actor = { stats = { level = noStat } },
  Creature = {},
  NPC = { stats = { dynamic = {} } },
}
package.loaded['scripts.s3.music.playlistState'] = setmetatable({}, {
  __index = function(_, key) return package.loaded['scripts.s3.music.playlistState'][key] end,
})
local PlaylistRules = require 'scripts.s3.music.playlistRules'

local Explore = [[return { { id = 'Explore', priority = 1000, tracks = { 'music/explore.mp3' },
  isValidCallback = function() return true end } }]]

---@param id string
---@param condition string
---@return string
local function playlist(id, condition)
  return StrFormat(
    [[return { { id = '%s', priority = 400, tracks = { 'music/%s.mp3' }, condition = %s } }]],
    id,
    id,
    condition
  )
end

---Start a game with a global script beside the player's.
---@param playlists table<string, string>
---@param variables table<string, number>
local function start(playlists, variables)
  playlists['playlists/a.lua'] = Explore
  local game = boot {
    plays = true,
    playlists = playlists,
    modules = { ['scripts.s3.music.playlistRules'] = PlaylistRules },
  }

  game.reads, game.news = 0, 0
  ---@type S3maphoreGlobalVariableNews[]
  local pending = {}
  local player = { id = 'player' }
  function player:sendEvent(name, data)
    assertEqual(name, 'S3maphoreGlobalVariables', 'the only event')
    pending[#pending + 1] = data
    game.news = game.news + 1
  end
  package.loaded['openmw.world'] = {
    mwscript = {
      getGlobalVariables = function()
        game.reads = game.reads + 1
        return variables
      end,
    },
  }
  local poll = require 'scripts.s3.music.globalVariablePoll'

  ---Let frames pass for both scripts, with what they say to each other arriving on the next one.
  ---@param count integer
  ---@param dt? number
  ---@return nil
  function game.frames(count, dt)
    for _ = 1, count do
      local arrived = pending
      pending = {}
      for index = 1, #arrived do
        game.script.eventHandlers.S3maphoreGlobalVariables(arrived[index])
      end

      local events = game.globalEvents()
      for index = #events, 1, -1 do
        if events[index].name == 'S3maphoreWatchGlobalVariables' then
          local request = table.remove(events, index).data
          assertEqual(request.player, 'player object', 'who asks')
          request.player = player
          poll.request(request)
        end
      end
      if dt == 0 then game.clock.real = game.clock.real + 0.016 end
      poll.update()
      game.tick(1, dt)
    end
  end

  game.start()
  game.frames(60)
  return game
end

---@return S3maphoreLoadProblem[]
local function problems() return require('scripts.s3.music.loadProblems').all() end

---@return nil
local function testDialogueSetsTheMood()
  local variables = { mymod_mood = 0, unrelated = 1 }
  local game = start({
    ['playlists/mood.lua'] = playlist(
      'dread',
      'When.all { When.isInCombat(false), When.globalVariable { MyMod_Mood = 3 } }'
    ),
  }, variables)
  assertEqual(game.music.track, 'music/explore.mp3', 'the variable is something else')
  assertEqual(game.news, 1, 'its first value')

  variables.unrelated = 2
  game.frames(200)
  assertEqual(game.news, 1, 'nothing is said while nothing changes')
  assert(game.reads < 12, 'about twice a second')

  -- A dialogue pauses the game.
  variables.mymod_mood = 3
  game.frames(60, 0)
  assertEqual(game.music.track, 'music/dread.mp3', 'the music follows a dialogue')

  variables.mymod_mood = 4
  game.frames(60)
  assertEqual(game.music.track, 'music/explore.mp3', 'and goes back')
  assertEqual(#problems(), 0, 'nothing is wrong')
end

---@return nil
local function testTheDead()
  local variables = { mymod_mood = 0 }
  local game = start({
    ['playlists/mood.lua'] = [[return { { id = 'dread', priority = 50, tracks = { 'music/dread.mp3' },
      interruptMode = INTERRUPT.Override, condition = When.globalVariable { MyMod_Mood = 3 } } }]],
  }, variables)

  game.player.dead = true
  game.script.eventHandlers.Died()
  game.frames(5)
  assertEqual(game.music.track, 'music/special/mw_death.mp3', 'the death track plays')

  variables.mymod_mood = 3
  game.frames(60)
  assertEqual(game.music.track, 'music/special/mw_death.mp3', 'and no variable cuts it off')
end

---@return nil
local function testFractions()
  -- What the engine makes of 0.1 and 0.7.
  local variables = { share = 0.10000000149011612 }
  local game = start({
    ['playlists/share.lua'] = playlist('share', 'When.globalVariable { Share = 0.1 }'),
  }, variables)
  assertEqual(game.music.track, 'music/share.mp3', 'a fraction is what was written')

  variables.share = 0.699999988079071
  game.frames(60)
  assertEqual(game.music.track, 'music/explore.mp3', 'another fraction')
  variables.share = -5
  game.frames(60)
  local rules = PlaylistRules.rules
  assert(rules.globalVariable { SHARE = { max = 0 } }, 'below zero, with no lower end')
  assert(rules.globalVariable { Other = 1, Share = -5 }, 'any one of them is enough')
  assert(not rules.globalVariable { Share = { min = -4 } }, 'out of range')

  variables.share = 1234567.5
  game.frames(60)
  assert(not rules.globalVariable { Share = { min = 1234568 } }, 'a large one is not rounded up')
  assert(rules.globalVariable { Share = { max = 1234568, min = 1234567 } }, 'nor down')
end

---@return nil
local function testNobodyAsks()
  local game = start({}, { mymod_mood = 3 })
  assertEqual(game.reads, 0, 'no variable is read')
  assertEqual(game.news, 0, 'and nothing is said')
end

---@return nil
local function testMissingVariable()
  local variables = { mymod_mood = 0 }
  local game = start({
    ['playlists/typo.lua'] = playlist('typo', 'When.globalVariable { MyMod_Moood = 3 }'),
    ['playlists/typos.lua'] = playlist(
      'typos',
      'When.isNot(When.any { When.globalVariable { mymod_moood = {} }, When.isInCombat(false) })'
    ),
  }, variables)
  game.frames(200)
  assertEqual(game.music.track, 'music/explore.mp3', 'it never matches')

  local found = problems()
  assertEqual(#found, 2, 'one problem for each playlist, once')
  assertEqual(found[1].file, 'playlists/typo.lua', 'the file it is in')
  assertEqual(
    found[1].reason,
    'Its playlist "typo" asks for the global variable "mymod_moood", which no installed mod has.',
    'what is wrong'
  )
  assertEqual(found[2].file, 'playlists/typos.lua', 'the other file')
end

---@return nil
local function testMistakesInAFile()
  start({
    ['playlists/typo.lua'] = playlist('typo', 'When.globalVariable { MyMod_Mood = { mni = 3 } }'),
  }, { mymod_mood = 0 })
  local found = problems()
  assertEqual(#found, 1, 'the file is skipped')
  assertEqual(found[1].file, 'playlists/typo.lua', 'and named')
  assert(found[1].detail:find('MyMod_Mood', 1, true), 'with the variable')
end

---@return nil
local function testPlaylistCode()
  local game = start({
    ['playlists/code.lua'] = [[return { { id = 'code', priority = 400, tracks = { 'music/code.mp3' },
      isValidCallback = function()
        local mood = Playback.state.globalVariables.MyMod_Mood
        return mood ~= nil and mood >= 3 and Playback.state.globalVariables.Nothing == nil
      end } }]],
  }, { mymod_mood = 3 })
  assertEqual(game.music.track, 'music/code.mp3', 'asking for a variable starts looking at it')
  assertEqual(game.logged '"nothing", which there is none of', 1, 'a name that is wrong is said')
end

---@return nil
local function testLaterPlaylist()
  local game = start({}, { mymod_mood = 3 })
  local When = require 'scripts.s3.music.playlistConditions.when'
  local Conditions = require 'scripts.s3.music.playlistConditions'
  local Catalog = require 'scripts.s3.music.playlistCatalog'
  Catalog.commit('mine', {
    kind = 'user',
    properties = { priority = 400, tracks = { 'music/mine.mp3' } },
    condition = Conditions.serialize(When.globalVariable { MyMod_Mood = 3 }),
  })
  game.frames(60)
  assertEqual(game.music.track, 'music/mine.mp3', 'a playlist made in the window')

  Catalog.commit('typo', {
    kind = 'user',
    properties = { priority = 300, tracks = { 'music/typo.mp3' } },
    condition = Conditions.serialize(When.globalVariable { MyMod_Moood = 3 }),
  })
  game.frames(60)
  assertEqual(problems()[1].file, 'typo', 'which has no file to name')

  Catalog.commit('again', {
    kind = 'user',
    properties = { priority = 300, tracks = { 'music/typo.mp3' } },
    condition = Conditions.serialize(When.globalVariable { MyMod_Moood = 4 }),
  })
  game.frames(60)
  assertEqual(#problems(), 2, 'the same mistake in a later playlist')
  assertEqual(problems()[2].file, 'again', 'which is named as well')
end

---@return nil
local function testNames()
  local game = start({}, { b = 1, a = 2 })
  local GlobalVariables = require 'scripts.s3.music.globalVariables'
  assertEqual(GlobalVariables.names(), nil, 'not known yet')
  game.frames(3, 0)
  assertEqual(table.concat(GlobalVariables.names() or {}, ' '), 'a b', 'every one there is')
  local reads = game.reads
  game.frames(100)
  assertEqual(game.reads, reads, 'which starts no looking')
end

testDialogueSetsTheMood()
testTheDead()
testFractions()
testNobodyAsks()
testMissingVariable()
testMistakesInAFile()
testPlaylistCode()
testLaterPlaylist()
testNames()

print 'S3maphore global variable tests passed'
