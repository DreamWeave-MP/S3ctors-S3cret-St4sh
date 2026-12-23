---@module 'doc.s3maphoreTypes'
---@omw-context player

---Music folders that are named after the place they are for, such as music/regions/west gash region/.

local Catalog = require 'scripts.s3.music.playlistCatalog'
local LoadProblems = require 'scripts.s3.music.loadProblems'
local Text = require 'scripts.s3.music.text'
local musicUtil = require 'scripts.s3.music.util'

local StrFormat, StrLower, StrMatch, StrSub = string.format, string.lower, string.match, string.sub

local NamedFolders = {}

---The folders whose songs belong to a playlist that is named after them, by the first folder below
---the parent. The parent itself is ''.
---@param parent string
---@return table<string, true>
local function foldersOfPlaylists(parent)
  local prefix = StrFormat('%s/', parent)
  local taken = {}

  local ids = Catalog.ids()
  for index = 1, #ids do
    local id = StrLower(ids[index])
    local folder = id == parent and ''
      or StrSub(id, 1, #prefix) == prefix and StrMatch(id, '^[^/]*', #prefix + 1)
    -- Saved edits have an ID too, also after their playlist file is gone.
    if folder and Catalog.source(ids[index]) then taken[folder] = true end
  end
  return taken
end

---The folders with songs in them that no playlist file uses.
---@param parent string Below music/, in lower case.
---@return string[] folders
---@return boolean isShared Whether a playlist file plays all of them besides, so any name is right.
function NamedFolders.of(parent)
  local prefix = StrFormat('music/%s/', parent)
  local tracks = musicUtil.getTracksFromDirectory(prefix)
  local folders, seen, isLoose = {}, {}, false
  if #tracks == 0 then return folders, false end

  local taken = foldersOfPlaylists(parent)
  for index = 1, #tracks do
    local folder = StrMatch(tracks[index], '^([^/]+)/', #prefix + 1)
    if not folder then
      isLoose = true
    elseif not seen[folder] and not taken[folder] then
      seen[folder] = true
      folders[#folders + 1] = folder
    end
  end

  if isLoose and not taken[''] then LoadProblems.add(prefix, Text 'FolderLoose') end
  return folders, taken[''] == true
end

return NamedFolders
