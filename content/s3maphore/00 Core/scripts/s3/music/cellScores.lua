---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlists of music/cells/: a folder in it plays in the place it is named after.

local core = require 'openmw.core'
local gameSelf = require 'openmw.self'

local FolderPlaylists = require 'scripts.s3.music.folderPlaylists'
local LoadProblems = require 'scripts.s3.music.loadProblems'
local NamedFolders = require 'scripts.s3.music.namedFolders'
local PlaylistPriority = require 'doc.playlistPriority'
local Text = require 'scripts.s3.music.text'
local When = require 'scripts.s3.music.playlistConditions.when'

local StrFormat = string.format

local Parent = 'cells'
local Owner = 'music/cells/'

-- Playlist files come first among equals, and the folder of one place is more particular than those.
local Priority = PlaylistPriority.CellExact - 1
local BattlePriority = PlaylistPriority.BattleMarker + 10

---@return S3maphoreSourcedPlaylist[]
local function playlists()
  local result = {}
  local folders, isShared = NamedFolders.of(Parent)

  for index = 1, #folders do
    local folder = folders[index]
    local ofFolder = FolderPlaylists.build {
      battlePriority = BattlePriority,
      condition = When.cellNameExact { folder },
      folder = StrFormat('%s/%s', Parent, folder),
      id = StrFormat('Cell/%s', folder),
      priority = Priority,
    }
    for playlist = 1, #ofFolder do
      result[#result + 1] = {
        origin = StrFormat('%s%s/', Owner, folder),
        owner = Owner,
        playlist = ofFolder[playlist],
      }
    end
  end

  if #folders > 0 and not isShared then
    core.sendGlobalEvent('S3maphoreFindCells', { names = folders, player = gameSelf.object })
  end
  return result
end

---Only global scripts can tell which places there are, and their answer comes later.
---@param names string[]
---@return nil
local function onNotFound(names)
  for index = 1, #names do
    LoadProblems.add(
      StrFormat('%s%s/', Owner, names[index]),
      Text('CellUnknown', { name = names[index] })
    )
  end
end

---@type S3maphoreCellScores
return { name = Owner, onNotFound = onNotFound, playlists = playlists }
