---@module 'doc.s3maphoreTypes'
---@omw-context none

---Whether every song a playlist plays is one of another playlist, so that it needs none of its own.
---@param playlist { fallback: PlaylistFallback? }
---@return boolean
return function(playlist)
  local fallback = playlist.fallback
  if not fallback or not fallback.playlists or #fallback.playlists == 0 then return false end
  return (fallback.playlistChance or 0.5) >= 1
end
