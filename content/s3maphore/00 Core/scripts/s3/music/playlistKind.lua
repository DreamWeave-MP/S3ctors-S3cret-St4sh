---@omw-context none

local tierOf = require 'scripts.s3.music.playlistTier'

---What a playlist is looked for under: its tier, or the stingers, which are apart from all of them.
---@param playlist { priority: number, trigger: string? }
---@return S3maphorePlaylistKind
return function(playlist)
  if playlist.trigger then return 'Stinger' end
  return tierOf(playlist.priority)
end
