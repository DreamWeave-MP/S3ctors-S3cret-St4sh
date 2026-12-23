---@module 'doc.s3maphoreTypes'
---@omw-context player

---Whom a playlist gets its songs from. One that borrows every time needs none of its own, and plays
---for as long as someone it borrows from has songs.

local MusicManager = require 'scripts.s3.music.musicManager'
local PlaylistSets = require 'scripts.s3.music.playlistSets'
local borrowsAlways = require 'scripts.s3.music.borrowsAlways'

local next = next

local Borrowing = {}

-- Playlists can borrow from each other in a circle.
---@type table<S3maphorePlaylist, true?>
local asking = {}

---The first playlist with songs of its own, from a playlist on to whom it borrows from.
---@param playlist S3maphorePlaylist
---@return S3maphorePlaylist?
function Borrowing.firstWithSongs(playlist)
  if next(playlist.tracks) ~= nil then return playlist end
  if asking[playlist] or not borrowsAlways(playlist) then return end

  asking[playlist] = true
  local found
  local lenders = playlist.fallback.playlists
  ---@cast lenders -nil
  for index = 1, #lenders do
    found = Borrowing.lender(lenders[index])
    if found then break end
  end
  asking[playlist] = nil
  return found
end

---Who the songs of a playlist are from in the end, when others may borrow from it.
---@param playlistId string
---@return S3maphorePlaylist?
function Borrowing.lender(playlistId)
  local playlist = MusicManager.registeredPlaylists[playlistId]
  if
    not playlist
    or playlist.trigger
    or playlist.silent
    or not playlist.active
    or not PlaylistSets.allows(playlistId)
  then
    return
  end
  return Borrowing.firstWithSongs(playlist)
end

---@param playlist S3maphorePlaylist
---@return boolean
function Borrowing.hasSongs(playlist) return Borrowing.firstWithSongs(playlist) ~= nil end

---Whether a playlist does what it is there for: it plays songs, or keeps the music quiet on purpose.
---@param playlist S3maphorePlaylist
---@return boolean
function Borrowing.canPlay(playlist) return playlist.silent == true or Borrowing.hasSongs(playlist) end

return Borrowing
