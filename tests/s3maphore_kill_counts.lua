---@omw-context none

---A playlist that waits for something to have died.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_kill_counts%.lua$' or '.'

package.path = table.concat({
  StrFormat('%s/content/h3lp_yours3lf/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  StrFormat('%s/tests/?.lua', root),
  package.path,
}, ';')

local boot = require('support.s3maphoreCore').boot

-- The rules as they are shipped, asking the state of the game that is started below.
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

local Playlists = {
  ['playlists/a.lua'] = [[return { { id = 'Explore', priority = 1000,
    tracks = { 'music/explore.mp3' }, isValidCallback = function() return true end } }]],
  ['playlists/b.lua'] = [[return { { id = 'Revenge', priority = 400,
    tracks = { 'music/revenge.mp3' }, condition = When.killCount { Mudcrab = { min = 2 } } } }]],
}

local game = boot {
  plays = true,
  playlists = Playlists,
  modules = { ['scripts.s3.music.playlistRules'] = PlaylistRules },
}
game.start()
local PlaylistState = require 'scripts.s3.music.playlistState'
local killCount = PlaylistRules.rules.killCount

assert(not killCount { mudcrab = {} }, 'none died')
assert(killCount { mudcrab = { max = 0 } }, 'which can be asked for')
PlaylistState.killCounts = { mudcrab = 1, rat = 4, TotalKills = 5 }
game.tick(10)
assert(game.music.track == 'music/explore.mp3', 'one is not enough')
PlaylistState.killCounts = { mudcrab = 2, rat = 4, TotalKills = 6 }
game.tick(10)
assert(game.music.track == 'music/revenge.mp3', 'the music follows the second death')

assert(killCount { Mudcrab = {} }, 'one is enough without a range')
assert(killCount { mudcrab = 2 } and not killCount { mudcrab = 1 }, 'exactly so many')
assert(killCount { totalkills = { min = 6 } }, 'all of them together')
assert(not killCount { TotalKills = { max = 5 } }, 'too many of them')
assert(killCount { cat = {}, rat = { max = 4, min = 4 } }, 'any one of them')

print 'S3maphore kill count tests passed'
