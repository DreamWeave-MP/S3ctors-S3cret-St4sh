---@module 'doc.s3maphoreTypes'
---@omw-context player

---Where playlists come from besides the files in Playlists/. They are asked after every file was read,
---in this order, and a playlist whose name is taken by then is left out.

local Songbooks = require 'scripts.s3.music.songbooks'

---@type S3maphorePlaylistSource[]
return {
  require 'scripts.s3.music.markerPlaylists',
  require 'scripts.s3.music.stingerFolders',
  require 'scripts.s3.music.themeFolders',
  Songbooks,
  require 'scripts.s3.music.cellScores',
  require 'scripts.s3.music.regionScores',
  require 'scripts.s3.music.worldMusic',
}
