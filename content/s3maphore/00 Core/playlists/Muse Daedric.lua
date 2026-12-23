---@module 'doc.playlistEnv'

---@type IDPresenceMap
local DaedricEnemyNames = {
  ['flame atronach'] = true,
  ['frost  atronach'] = true,
  ['nomeg gwai'] = true,
  ['storm atronach'] = true,
  ['clannfear'] = true,
  ['daedroth'] = true,
  ['hrelvesuu'] = true,
  ['menta na'] = true,
  ['anhaedra'] = true,
  ['dremora'] = true,
  ['krazzt'] = true,
  ['dremora lord'] = true,
  ['lord dregas volar'] = true,
  ['golden saint'] = true,
  ['staada'] = true,
  ['hunger'] = true,
  ['ogrim'] = true,
  ['ogrim titan'] = true,
  ['scamp'] = true,
  ['lustidrike'] = true,
  ['creeper'] = true,
  ['winged twilight'] = true,
  ['molag grunda'] = true,
}

---@type S3maphorePlaylist[]
return {
  {
    -- 'MUSE - Daedric Ruins',
    id = 'ms/cell/daedric',
    priority = PlaylistPriority.Tileset,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.objectExact(Tilesets.Daedric),
    },
  },
  {
    -- 'MUSE - Daedric Enemies',
    id = 'ms/combat/daedric',
    priority = PlaylistPriority.BattleMod,
    randomize = true,

    condition = When.all {
      When.isInCombat(true),
      When.combatTargetExact(DaedricEnemyNames),
    },
  },
}
