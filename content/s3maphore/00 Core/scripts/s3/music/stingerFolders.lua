---@module 'doc.s3maphoreTypes'
---@omw-context player

---The stingers that music makes by itself: music/stingers/<trigger>/. Folders in there only sort the
---songs.

local LoadProblems = require 'scripts.s3.music.loadProblems'
local PlaylistPriority = require 'doc.playlistPriority'
local StingerTriggers = require 'scripts.s3.music.stingerTriggers'
local Text = require 'scripts.s3.music.text'
local When = require 'scripts.s3.music.playlistConditions.when'
local readFolders = require 'scripts.s3.music.musicFolders'

local StrFormat, TableConcat = string.format, table.concat

local Root = 'music/stingers/'

---@return S3maphoreSourcedPlaylist[]
local function playlists()
  local folders, loose = readFolders(Root)
  local entries, byTrigger = {}, {}
  local triggers = TableConcat(StingerTriggers.known, Text 'ListSeparator')

  if #loose > 0 then
    LoadProblems.add(
      Root,
      Text('StingerLoose', { count = #loose, song = loose[1], triggers = triggers })
    )
  end

  for index = 1, #folders do
    local folder = folders[index]
    local trigger, tracks = StingerTriggers.canonical(folder.name), folder.tracks

    if #tracks == 0 then
      LoadProblems.add(folder.path, Text 'FolderSilent')
    elseif byTrigger[trigger] then
      -- The same trigger, written another way.
      local all = byTrigger[trigger]
      for trackIndex = 1, #tracks do
        all[#all + 1] = tracks[trackIndex]
      end
    else
      if not StingerTriggers.isKnown(trigger) then
        LoadProblems.add(
          folder.path,
          Text('StingerUnknown', { trigger = folder.name, triggers = triggers })
        )
      end
      byTrigger[trigger] = tracks
      entries[#entries + 1] = {
        origin = folder.path,
        owner = StrFormat('%s%s/', Root, trigger),
        playlist = {
          condition = When.all {},
          id = StrFormat('stingers/%s', trigger),
          priority = PlaylistPriority.Explore,
          randomize = true,
          tracks = tracks,
          trigger = trigger,
        },
      }
    end
  end

  return entries
end

---@type S3maphorePlaylistSource
return { name = Root, playlists = playlists }
