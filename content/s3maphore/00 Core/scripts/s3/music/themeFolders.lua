---@module 'doc.s3maphoreTypes'
---@omw-context player

---The themes that music makes by itself: music/themes/<id>/ plays while the player talks to that
---person, or to someone of that faction, class or race. Folders in there only sort the songs.

local InterruptMode = require 'scripts.s3.music.enum.interruptMode'
local LoadProblems = require 'scripts.s3.music.loadProblems'
local PlaylistPriority = require 'doc.playlistPriority'
local Speaker = require 'scripts.s3.music.speaker'
local Text = require 'scripts.s3.music.text'
local When = require 'scripts.s3.music.playlistConditions.when'
local readFolders = require 'scripts.s3.music.musicFolders'

local StrFormat = string.format

local Root = 'music/themes/'

---What a folder is named after, the most exact first.
---@param name string
---@return integer?
local function kindOf(name)
  for index = 1, #Speaker.kinds do
    if Speaker.kinds[index].find(name) then return index end
  end
end

---@return S3maphoreSourcedPlaylist[]
local function playlists()
  local folders, loose = readFolders(Root)
  local entries = {}

  if #loose > 0 then
    LoadProblems.add(Root, Text('ThemeLoose', { count = #loose, song = loose[1] }))
  end

  for index = 1, #folders do
    local folder = folders[index]
    local kind = kindOf(folder.name)

    if not kind then
      LoadProblems.add(folder.path, Text('ThemeUnknown', { name = folder.name }))
    elseif #folder.tracks == 0 then
      LoadProblems.add(folder.path, Text 'FolderSilent')
    else
      entries[#entries + 1] = {
        origin = folder.path,
        owner = folder.path,
        playlist = {
          condition = When[Speaker.kinds[kind].rule] { folder.name },
          id = StrFormat('themes/%s', folder.name),
          interruptMode = InterruptMode.Override,
          -- The theme of a person goes before the one of the faction, and so on.
          priority = PlaylistPriority.Theme + kind - #Speaker.kinds,
          randomize = true,
          tracks = folder.tracks,
        },
      }
    end
  end

  return entries
end

---@type S3maphorePlaylistSource
return { name = Root, playlists = playlists }
