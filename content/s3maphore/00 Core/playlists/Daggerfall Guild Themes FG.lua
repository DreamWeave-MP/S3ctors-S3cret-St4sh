---@type CellMatchPatterns
local fgMatches = {
  allowed = {
    'guild of fighters',
    'fighter\'s guild',
  },

  disallowed = {},
}

---@type S3maphorePlaylist[]
return {
  {
    id = 'Daggerfall Guild Themes FG',

    tracks = {
      'em_dynamicMusic/fighter_1.mp3',
    },

    -- Uses faction priority to override TR playlists
    priority = PlaylistPriority.Faction - 2,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.cellIsExterior(false),
      When.cellNameMatch(fgMatches),
    },
  },
}
