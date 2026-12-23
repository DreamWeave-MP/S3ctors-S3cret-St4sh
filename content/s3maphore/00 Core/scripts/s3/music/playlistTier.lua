---@omw-context none

local PlaylistPriority = require 'doc.playlistPriority'

---The tier a priority puts a playlist in. Tiers are looked through one at a time, so a playlist of
---one never competes with a playlist of another.
---@param priority number
---@return S3maphorePlaylistTier
return function(priority)
  if priority <= PlaylistPriority.Special then return 'Special' end
  if priority <= PlaylistPriority.BattleVanilla then return 'Battle' end
  return 'Explore'
end
