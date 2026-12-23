---@omw-context player
---@module 'doc.playlistEnv'

---@type IDPresenceMap
local AshlandsRegions = {
  ['ashlands region'] = true,
  ['molag amur region'] = true,
  ['molag mar region'] = true,
}

---@type S3maphorePlaylist[]
return {
  {
    id = 'ms/region/ashlands pack',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellIsExterior(true),
      When.region(AshlandsRegions),
    },
  },
  {
    id = 'ms/region/ascadian isles region',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellIsExterior(true),
      When.region { 'ascadian isles region' },
    },
  },
  {
    id = 'ms/region/azura\'s coast region',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellIsExterior(true),
      When.region { 'azura\'s coast region' },
    },
  },
  {
    id = 'ms/region/bitter coast region',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellIsExterior(true),
      When.region { 'bitter coast region' },
    },
  },
  {
    id = 'ms/region/grazelands region',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellIsExterior(true),
      When.region { 'grazelands region' },
    },
  },
  {
    id = 'ms/region/red mountain region',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellIsExterior(true),
      When.region { 'red mountain region' },
    },
  },
  {
    id = 'ms/region/sheogorad region',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellIsExterior(true),
      When.region { 'sheogorad' },
    },
  },
  {
    id = 'ms/region/west gash region',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellIsExterior(true),
      When.region { 'west gash region' },
    },
  },
}
