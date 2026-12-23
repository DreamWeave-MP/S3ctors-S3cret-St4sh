---@omw-context none

---What a music folder and the folders in it become.

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_folder_playlists%.lua$' or '.'
package.path = table.concat({
  root .. '/content/s3maphore/00 Core/?.lua',
  root .. '/content/s3maphore/00 Core/?/init.lua',
  package.path,
}, ';')

local Files = {
  'music/balmora/one.mp3',
  'music/balmora/album/two.mp3',
  'music/balmora/cover.jpg',
  'music/balmora/combat/fight.ogg',
  'music/balmora/night/quiet.mp3',
  'music/balmora/night/deeper/late.mp3',
  'music/pelagiad/night/only.mp3',
}

package.preload['scripts.s3.music.util'] = function()
  return {
    getTracksFromDirectory = function(prefix)
      local result = {}
      for index = 1, #Files do
        local file = Files[index]
        if file:sub(1, #prefix) == prefix and not file:find '%.jpg$' then
          result[#result + 1] = file
        end
      end
      return result
    end,
  }
end

local FolderPlaylists = require 'scripts.s3.music.folderPlaylists'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local When = require 'scripts.s3.music.playlistConditions.when'

local Here = When.region { 'west gash region' }

---@param playlist S3maphorePlaylist
---@param id string
---@param priority number
---@param tracks string
---@param condition S3maphoreConditionNode
---@return nil
local function check(playlist, id, priority, tracks, condition)
  assert(playlist and playlist.id == id, id)
  assert(playlist.priority == priority, id .. ' priority')
  assert(table.concat(playlist.tracks, ' ') == tracks, id .. ' tracks')
  assert(PlaylistConditions.equals(playlist.condition, condition), id .. ' condition')
end

local balmora = FolderPlaylists.build {
  battlePriority = 150,
  condition = Here,
  folder = 'Balmora',
  id = 'Balmora',
  priority = 250,
}
assert(#balmora == 3, 'only what there are songs for')
check(balmora[1], 'Balmora/combat', 150, 'music/balmora/combat/fight.ogg', Here)
check(
  balmora[2],
  'Balmora/night',
  249,
  'music/balmora/night/quiet.mp3 music/balmora/night/deeper/late.mp3',
  When.all { Here, When.timeOfDay(20, 6) }
)
check(balmora[3], 'Balmora', 250, 'music/balmora/one.mp3 music/balmora/album/two.mp3', Here)

local pelagiad = FolderPlaylists.build {
  battlePriority = 150,
  condition = Here,
  folder = 'pelagiad',
  id = 'Pelagiad',
  layers = {
    { name = 'inner', condition = When.cellIsExterior(false) },
    { name = 'night', condition = When.isInCombat(false) },
  },
  priority = 250,
}
assert(#pelagiad == 1, 'a folder with nothing right in it')
check(
  pelagiad[1],
  'Pelagiad/night',
  249,
  'music/pelagiad/night/only.mp3',
  When.all { Here, When.isInCombat(false) }
)

assert(#FolderPlaylists.build {
  battlePriority = 150,
  condition = Here,
  folder = 'nowhere',
  id = 'Nowhere',
  priority = 250,
} == 0, 'a folder that is not there')

print 'S3maphore folder playlist tests passed'
