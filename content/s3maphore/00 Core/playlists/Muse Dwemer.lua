---@module 'doc.playlistEnv'

---@type IDPresenceMap
local DwemerEnemyNames = {
  ['centurion sphere'] = true,
  ['centurion spider'] = true,
  ['shock centurion'] = true,
  ['steam centurion'] = true,
  ['steam guardian'] = true,
  ['dwarven spectre'] = true,
  ['dahrk mezalf'] = true,
  ['hulking fabricant'] = true,
  ['verminous fabricant'] = true,
  ['imperfect'] = true,
  ['advanced steam centurion'] = true,
  ['centurion archer'] = true,
  ['repair spider'] = true,
  ['centurion spiderling'] = true,
  ['luminarium spider'] = true,
}

---@type S3maphorePlaylist[]
return {
  {
    -- 'MUSE - Dwemer Ruins',
    id = 'ms/cell/dwemer',
    priority = PlaylistPriority.Tileset,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.objectExact(Tilesets.Dwemer),
    },
  },
  {
    -- 'MUSE - Dwemer Enemies',
    id = 'ms/combat/dwemer',
    priority = PlaylistPriority.BattleMod,
    randomize = true,

    condition = When.combatTargetExact(DwemerEnemyNames),
  },
}
