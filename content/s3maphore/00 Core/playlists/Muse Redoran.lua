---@module 'doc.playlistEnv'

---@type NumericPresenceMap
local redoranFactionRule = {
  redoran = { min = 1 },
}

---@type CellMatchPatterns
local RedoranCellNames = {
  allowed = {
    'ald-ruhn',
    'maar gan',
    'ald velothi',
    'khuul',
    'indarys manor',
    'gnisis',
  },

  disallowed = {
    'sewers',
    'eggmine',
  },
}

---@type S3maphorePlaylist[]
return {
  {
    -- 'MUSE - Redoran Settlement',
    id = 'ms/cell/redoran',
    priority = PlaylistPriority.Faction,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellNameMatch(RedoranCellNames),
    },
  },
  {
    -- 'MUSE - Redoran Enemies',
    id = 'ms/combat/redoran',
    priority = PlaylistPriority.BattleMod,

    condition = When.all {
      When.isInCombat(true),
      When.combatTargetFaction(redoranFactionRule),
    },
  },
}
