---@type IDPresenceMap
local VivecCells = {
  ['vivec, palace of vivec'] = true,
}

---@type IDPresenceMap
local VivecCombatTargets = {
  ['vivec'] = true,
}

---@type S3maphorePlaylist[]
return {
  {
    id = 'ms/cell/vivec/vivecpalace',
    priority = PlaylistPriority.Faction - 1,
    tracks = {
      'ms/cell/vivec/vivecpalace.mp3',
    },
    randomize = true,

    condition = When.all {
      When.cellIsExterior(false),
      When.cellNameExact(VivecCells),
    },
  },
  {
    id = 'ms/combat/vivec',
    priority = PlaylistPriority.BattleMod - 1,
    randomize = true,

    condition = When.all {
      When.isInCombat(true),
      When.combatTargetExact(VivecCombatTargets),
    },
  },
}
