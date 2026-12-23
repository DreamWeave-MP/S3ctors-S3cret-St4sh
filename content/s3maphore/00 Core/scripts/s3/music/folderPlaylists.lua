---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlists a music folder makes by itself: one of its songs, and one of each folder in it whose
---name has a meaning, such as `night`. Those come before the rest. Folders of any other name only
---sort the songs.

local When = require 'scripts.s3.music.playlistConditions.when'
local musicUtil = require 'scripts.s3.music.util'

local StrFormat, StrLower, StrMatch, StrSub = string.format, string.lower, string.match, string.sub

local Combat = 'combat'

local FolderPlaylists = {}

---@type S3maphoreFolderLayer[]
FolderPlaylists.TimeLayers = {
  { name = 'day', condition = When.timeOfDay(6, 20) },
  { name = 'night', condition = When.timeOfDay(20, 6) },
}

---The songs of a music folder by the layer they are for, and the rest under ''.
---@param folder string Below music/.
---@param layers S3maphoreFolderLayer[]
---@return table<string, string[]>
local function songsByLayer(folder, layers)
  local prefix = StrFormat('music/%s/', StrLower(folder))
  local result = { [Combat] = {}, [''] = {} }
  for index = 1, #layers do
    result[layers[index].name] = {}
  end

  local tracks = musicUtil.getTracksFromDirectory(prefix)
  for index = 1, #tracks do
    local below = StrMatch(StrSub(tracks[index], #prefix + 1), '^([^/]+)/')
    local songs = result[below and StrLower(below) or ''] or result['']
    songs[#songs + 1] = tracks[index]
  end
  return result
end

---Only what there are songs for.
---@param options S3maphoreFolderPlaylistOptions
---@return S3maphorePlaylist[]
function FolderPlaylists.build(options)
  local layers = options.layers or FolderPlaylists.TimeLayers
  local songs = songsByLayer(options.folder, layers)
  local result = {}

  ---@param layer string
  ---@param priority number
  ---@param condition S3maphoreConditionNode
  ---@return nil
  local function add(layer, priority, condition)
    if #songs[layer] == 0 then return end
    result[#result + 1] = {
      condition = condition,
      id = layer == '' and options.id or StrFormat('%s/%s', options.id, layer),
      priority = priority,
      randomize = true,
      tracks = songs[layer],
    }
  end

  add(Combat, options.battlePriority, options.condition)
  for index = 1, #layers do
    local layer = layers[index]
    add(
      layer.name,
      options.priority - #layers + index - 1,
      When.all { options.condition, layer.condition }
    )
  end
  add('', options.priority, options.condition)

  return result
end

return FolderPlaylists
