---@module 'doc.playlistEnv'

---@type CellMatchPatterns
local ImperialPatterns = {
  disallowed = {
    'sewer',
    'dungeon',
    'fields',
  },
  allowed = {
    'firewatch',
    'helnim',
    'old ebonheart',
    'teyn',
  },
}

---@type CellMatchPatterns
local IndorilPatterns = {
  allowed = {
    'ammar',
    'akamora',
    'bisandryon',
    'bosmora',
    'enamor dayn',
    'sailen',
    'dreynim',
    'gorne',
    'roa dyr',
    'meralag',
    'vhul',
    'dondril',
    'aimrah',
    'felms ithul',
    'saveri',
    'eravan',
    'selyn',
    'velonith',
    'rilsoan',
    'darvonis',
    'othrenis',
  },
  disallowed = {
    'sewer',
    'dungeon',
  },
}

---@type CellMatchPatterns
local TelvanniSettlementMatches = {
  allowed = {
    'alt bosara',
    'gah sadrith',
    'llothanis',
    'marog',
    'tel aranyon',
    'tel mothrivra',
    'tel muthada',
    'tel oren',
    'tel ouada',
    'verulas pass',
  },
  disallowed = {
    'dungeon',
    'sewer',
  },
}

---@type CellMatchPatterns
local TempleSettlementMatches = {
  allowed = {
    'necrom',
    'almas thirr',
  },
  disallowed = {
    'dungeon',
    'sewer',
  },
}

---@type CellMatchPatterns
local PortTelvannisPatterns = {
  allowed = {
    'port telvannis',
  },

  disallowed = {},
}

---@type IDPresenceMap
local OrethanRegions = {
  ['alt orethan region'] = true,
  ['lan orethan region'] = true,
}

---@type IDPresenceMap
local MournholdRegions = {
  ['mephalan vales region'] = true,
  ['sundered scar region'] = true,
  ['nedothril region'] = true,
}

---@type IDPresenceMap
local SeaRegions = {
  ['padomaic ocean region'] = true,
  ['sea of ghosts region'] = true,
}

---@type IDPresenceMap
local TelvannisRegions = {
  ['aranyon pass region'] = true,
  ['boethiah\'s spine region'] = true,
  ['molag ruhn region'] = true,
  ['dagon urul region'] = true,
  ['molagreahd region'] = true,
  ['sunad mora region'] = true,
  ['telvanni isles region'] = true,
}

---@type IDPresenceMap
local ThirrRegions = {
  ['roth roryn region'] = true,
  ['thirr valley region'] = true,
  ['othreleth woods region'] = true,
}

---@type IDPresenceMap
local UpperVelothisRegions = {
  ['clambering moor region'] = true,
  ['velothi mountains region'] = true,
  ['uld vraech region'] = true,
}

---@type IDPresenceMap
local TContentFiles = {
  ['tr_mainland.esm'] = true,
}

---@type CellMatchPatterns
local TombCellMatches = {
  allowed = {
    'ancestral tomb',
    'barrow',
    'burial',
  },

  disallowed = {},
}

---@type PlaylistFallback
local TRFallbackData = {
  tracks = {
    'ms/general/trairdepths/dreamy athmospheres 1.mp3',
    'ms/general/trairdepths/dreamy athmospheres 2.mp3',
  },
  playlistChance = 0.60,
}

---@type PlaylistFallback
local TRDungeonFallback = {
  tracks = {
    'ms/general/tr dungeon/darkness.mp3',
  },
  playlistChance = 0.33,
}

---@type S3maphorePlaylist[]
return {
  {
    id = 'ms/region/aanthirin',
    priority = PlaylistPriority.Region,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.region { 'aanthirin region' },
  },
  {
    id = 'Tamriel Rebuilt - Thirr',
    priority = PlaylistPriority.Region,
    randomize = true,

    tracks = {
      'ms/region/aanthirin/thirr.mp3',
      'ms/region/aanthirin/thirr 1.mp3',
      'ms/region/aanthirin/thirr 2.mp3',
    },

    fallback = TRFallbackData,

    condition = When.region(ThirrRegions),
  },
  {
    id = 'ms/region/armun ashlands region',
    priority = PlaylistPriority.Region,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.region { 'armun ashlands region' },
  },
  {
    id = 'ms/region/grey meadows region',
    priority = PlaylistPriority.Region,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.region { 'grey meadows region' },
  },
  {
    id = 'ms/region/alt orethan region',
    priority = PlaylistPriority.Never,
    interruptMode = INTERRUPT.Me,
    randomize = true,

    condition = When.any {},
  },
  {
    id = 'ms/region/lan orethan',
    priority = PlaylistPriority.Region,
    randomize = true,

    fallback = {
      playlists = {
        'ms/region/alt orethan region',
      },
      tracks = {
        'ms/general/trairdepths/dreamy athmospheres 1.mp3',
        'ms/general/trairdepths/dreamy athmospheres 2.mp3',
      },
      playlistChance = 0.60,
    },

    condition = When.region(OrethanRegions),
  },
  {
    id = 'ms/interior/tr dwemer',
    priority = PlaylistPriority.Tileset - 1,
    randomize = true,

    fallback = TRDungeonFallback,

    condition = When.all {
      When.cellIsExterior(false),
      When.staticContentFile(TContentFiles),
      When.objectExact(Tilesets.Dwemer),
    },
  },
  {
    id = 'ms/interior/tr cave',
    priority = PlaylistPriority.Tileset,
    randomize = true,

    fallback = TRDungeonFallback,

    condition = When.all {
      When.cellIsExterior(false),
      When.staticContentFile(TContentFiles),
      When.objectExact(Tilesets.Cave),
    },
  },
  {
    id = 'ms/interior/tr tomb',
    priority = PlaylistPriority.Tileset,
    randomize = true,

    fallback = TRDungeonFallback,

    condition = When.all {
      When.cellIsExterior(false),
      When.staticContentFile(TContentFiles),
      When.cellNameMatch(TombCellMatches),
    },
  },
  {
    id = 'ms/region/mournhold hills',
    priority = PlaylistPriority.Region,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.region(MournholdRegions),
  },
  {
    id = 'ms/cell/imperialcity',
    priority = PlaylistPriority.CellMatch,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.cellNameMatch(ImperialPatterns),
  },
  {
    id = 'ms/cell/mourncity',
    priority = PlaylistPriority.City,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.cellNameMatch(IndorilPatterns),
  },
  {
    id = 'ms/region/telvanni isles',
    priority = PlaylistPriority.CellMatch,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.cellNameMatch(PortTelvannisPatterns),
  },
  {
    id = 'ms/cell/telcity',
    priority = PlaylistPriority.City,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.cellNameMatch(TelvanniSettlementMatches),
  },
  {
    id = 'ms/region/sacred lands region',
    priority = PlaylistPriority.CellMatch,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.cellNameMatch(TempleSettlementMatches),
  },
  {
    id = 'sacred lands region fallback',
    priority = PlaylistPriority.Region,
    randomize = true,

    -- What plays in the region's settlements, out in the wilds.
    tracks = {
      'ms/region/sacred lands region/sacred lands 1.mp3',
      'ms/region/sacred lands region/sacred lands 2.mp3',
      'ms/region/sacred lands region/sacred lands 3.mp3',
      'ms/region/sacred lands region/sacred lands 4.mp3',
    },

    condition = When.region { 'sacred lands region' },
  },
  {
    id = 'ms/region/seas',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.region(SeaRegions),
  },
  {
    id = 'ms/region/telvannis',
    priority = PlaylistPriority.Region,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.region(TelvannisRegions),
  },
  {
    id = 'ms/region/velothis upper',
    priority = PlaylistPriority.Region,
    randomize = true,

    fallback = TRFallbackData,

    condition = When.region(UpperVelothisRegions),
  },
}
