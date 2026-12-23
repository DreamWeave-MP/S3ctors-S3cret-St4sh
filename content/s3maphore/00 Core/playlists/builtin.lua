---@module 'doc.playlistEnv'

---@type S3maphorePlaylist[]
return {
  {
    id = 'Explore',
    priority = PlaylistPriority.Explore,
    randomize = true,

    condition = When.isExploring(true),
  },
  {
    id = 'Battle',
    priority = PlaylistPriority.BattleVanilla,
    randomize = true,

    condition = When.isInCombat(true),
  },
}
