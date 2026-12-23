---@omw-context player

---@type IDPresenceMap
local AlmalexiaCells = {
  ['mournhold temple: high chapel'] = true,
}

---@type IDPresenceMap
local AlmalexiaCombatTargets = {
  ['almalexia'] = true,
}

---@type S3maphorePlaylist[]
return {
  {
    id = 'ms/cell/almalexia',
    priority = PlaylistPriority.City,
    randomize = true,

    condition = When.all {
      When.cellIsExterior(false),
      When.cellNameExact(AlmalexiaCells),
    },
  },
  {
    id = 'ms/combat/almalexia',
    priority = PlaylistPriority.BattleMod - 1,
    randomize = true,

    condition = When.all {
      When.isInCombat(true),
      When.combatTargetExact(AlmalexiaCombatTargets),
    },
  },
}
