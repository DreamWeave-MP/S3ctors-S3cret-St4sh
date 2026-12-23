---@module 'doc.playlistEnv'

---@type CellMatchPatterns
local ShotnCityPatterns = {
  allowed = {
    'karthwasten',
    'dragonstar',
    'karthgad',
    'ruari',
    'uramok',
    'blood paw lodge',
    'even odds inn',
    'mairager',
    'nargozh',
    'bailcnoss',
    'merduibh',
    'haimtir',
    'criaglorc',
    'vorngyd\'s stand',
    'markarth side',
    'fenhru',
    'lugarsh',
    'cairac',
    'beorinhal',
    'fenrald\'s bend',
    'old hrol\'dan',
  },

  disallowed = {
    'sewer',
    'dungeon',
  },
}

---@type IDPresenceMap
local ShotnRegions = {
  ['druadach highlands region'] = true,
  ['lorchwuir heath region'] = true,
  ['midkarth region'] = true,
  ['vorndgad forest region'] = true,
  ['sundered hills region'] = true,
  ['solitude forest region'] = true,
  ['vaalstag highlands region'] = true,
  ['grey plains region'] = true,
  ['kilkreath mountains region'] = true,
}

return {
  {
    id = 'shotn/city',
    priority = PlaylistPriority.City,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellNameMatch(ShotnCityPatterns),
    },
  },
  {
    id = 'shotn/wilds',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.region(ShotnRegions),
    },
  },
  {
    id = 'shotn/combat-city',
    priority = PlaylistPriority.BattleMod,
    randomize = true,

    condition = When.all {
      When.isInCombat(true),
      When.cellNameMatch(ShotnCityPatterns),
    },
  },
  {
    id = 'shotn/combat-wilds',
    priority = PlaylistPriority.BattleMod,
    randomize = true,

    condition = When.all {
      When.isInCombat(true),
      When.region(ShotnRegions),
    },
  },
}
