---@module 'doc.playlistEnv'

---@type CellMatchPatterns
local HlaaluCellNames = {
  allowed = {
    'balmora',
    'suran',
    'gnaar mok',
    'hla oad',
    'rethan manor',
    'arvel plantation',
    'arano plantation',
    'dren plantation',
    'omani manor',
    'ules manor',
    'gro-bagrat plantation',
    'narsis',
    'bal foyen',
    'hlan oek',
    'hlerynhul',
    'othmura',
    'shipal-sharai',
    'arvud',
    'gol mok',
    'idathren',
    'indal-ruhn',
    'menaan',
    'omaynis',
    'sadrathim',
    'mundrethi plantation',
    'oran plantation',
    'vathras plantation',
  },
  disallowed = {
    'sewers',
    'catacombs',
  },
}

---@type IDPresenceMap
local HlaaluCatacombNames = {
  ['narsis, catacombs: gateway'] = true,
  ['narsis, catacombs: chamber of narsara'] = true,
}

---@type NumericPresenceMap
local hlaaluFactionData = {
  hlaalu = { min = 1 },
}

---@type S3maphorePlaylist[]
return {
  {
    -- 'MUSE - Hlaalu Settlement',
    id = 'ms/cell/hlaalu',
    priority = PlaylistPriority.Faction,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.any {
        When.cellNameExact(HlaaluCatacombNames),
        When.cellNameMatch(HlaaluCellNames),
      },
    },
  },
  {
    -- 'MUSE - Hlaalu Enemies',
    id = 'ms/combat/hlaalu',
    priority = PlaylistPriority.BattleMod,
    randomize = true,

    condition = When.all {
      When.isInCombat(true),
      When.combatTargetFaction(hlaaluFactionData),
    },
  },
}
