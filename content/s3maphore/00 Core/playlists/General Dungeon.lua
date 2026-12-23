---@module 'doc.playlistEnv'

---@type S3maphorePlaylist[]
return {
  {
    id = 's3/dungeon',
    priority = PlaylistPriority.Tileset + 1,
    randomize = true,
    condition = When.all {
      When.cellIsExterior(false),
      When.cellHasHostileActors(true),
      When.isInCombat(false),
    },
  },
  {
    id = 's3/dungeon-combat',
    priority = PlaylistPriority.BattleMod - 2,
    randomize = true,
    condition = When.all {
      When.cellIsExterior(false),
      When.cellHasHostileActors(true),
      When.isInCombat(true),
    },
  },
}
