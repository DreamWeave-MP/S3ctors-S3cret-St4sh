---@type CellMatchPatterns
local mgMatches = {
  allowed = {
    'guild of mages',
    'mage\'s guild',
  },

  disallowed = {},
}

---@type S3maphorePlaylist[]
return {
  {
    id = 'Daggerfall Guild Themes MG',

    tracks = {
      'em_dynamicMusic/mage_2.mp3',
      'em_dynamicMusic/mage_3.mp3',
    },

    -- Uses faction priority to override TR playlists
    priority = PlaylistPriority.Faction - 2,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellIsExterior(false),
      When.cellNameMatch(mgMatches),
    },
  },
}
