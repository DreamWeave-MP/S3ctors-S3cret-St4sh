---@module 'doc.s3maphoreTypes'
---@omw-context menu|player

---The triggers S3maphore has, and what pulls them until the player picks something else.

local input = require 'openmw.input'

---@type table<'Open'|'Previous'|'Skip', S3maphoreKeyTrigger>
return {
  Open = {
    key = 'S3maphoreOpenPlaylists',
    slots = {
      { id = 'S3maphoreOpenPlaylists.keyboard', name = 'OpenPlaylistsKey', default = input.KEY.F6 },
      { id = 'S3maphoreOpenPlaylists.controller', name = 'OpenPlaylistsButton' },
    },
  },
  Previous = {
    key = 'S3maphorePreviousSong',
    slots = {
      {
        id = 'S3maphorePreviousSong.keyboard',
        name = 'PreviousSongKey',
        default = input.KEY.F7,
      },
      { id = 'S3maphorePreviousSong.controller', name = 'PreviousSongButton' },
    },
  },
  Skip = {
    key = 'S3maphoreSkipSong',
    slots = {
      { id = 'S3maphoreSkipSong.keyboard', name = 'SkipSongKey', default = input.KEY.F8 },
      { id = 'S3maphoreSkipSong.controller', name = 'SkipSongButton' },
    },
  },
}
