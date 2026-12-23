---@module 'doc.s3maphoreTypes'
---@omw-context player

---A playlist someone shared, read from its text. That is code, so it is run with nothing in reach
---but what a playlist is written with.

local markup = require 'openmw.markup'
local util = require 'openmw.util'

local SharedDetails = require 'scripts.s3.music.sharedDetails'

local MathHuge, PCall, StrGsub, Type = math.huge, pcall, string.gsub, type

local InterruptMode = require 'scripts.s3.music.enum.interruptMode'
local PlaylistPriority = require 'doc.playlistPriority'
local Tilesets = require 'doc.tilesets'
local When = require 'scripts.s3.music.playlistConditions.when'

---@param text string
---@return S3maphorePlaylist? playlist
---@return table? details What the names and credits say, as in a metadata file.
return function(text)
  text = StrGsub(text, '\r\n?', '\n')
  local compiled, chunk = PCall(util.loadCode, text, {
    INTERRUPT = InterruptMode,
    math = { huge = MathHuge },
    PlaylistPriority = PlaylistPriority,
    Tilesets = Tilesets,
    When = When,
  })
  if not compiled then return end

  local ran, playlists = PCall(chunk)
  local playlist = ran and Type(playlists) == 'table' and #playlists == 1 and playlists[1]
  if Type(playlist) ~= 'table' or Type(playlist.id) ~= 'string' then return end

  local yaml = SharedDetails.find(text)
  local read, details = PCall(markup.decodeYaml, yaml or '')
  return playlist, yaml and read and Type(details) == 'table' and details or nil
end
