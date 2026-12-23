---@module 'doc.playlistEnv'

---@type IDPresenceMap
local FelsaadRegions = {
  ['felsaad coast region'] = true,
  ['thirsk region'] = true,
}

---@type CellMatchPatterns
local LakeMatches = {
  allowed = {
    'fjalding',
  },

  disallowed = {},
}

---@type CellMatchPatterns
local TownMatches = {
  allowed = {
    'solstheim',
    'skaal village',
    'raven rock',
    'frostmoth',
  },

  disallowed = {},
}

---@type S3maphorePlaylist[]
return {
  {
    id = 'Vindswept Solstheim - Lake',
    priority = PlaylistPriority.CellMatch,
    randomize = true,

    tracks = {
      'Vindsvept/Celtic Folk Music - Vindsvept - Lake of Light.mp3',
    },

    condition = When.all {
      When.isInCombat(false),
      When.cellNameMatch(LakeMatches),
    },
  },
  {
    -- Make a nighttime variant of this playlist
    id = 'Vindsvept Solstheim - Town',
    priority = PlaylistPriority.City,
    randomize = true,

    tracks = {
      'Vindsvept/Tavern Folk Music - Vindsvept - Hearthfire.mp3',
      'Vindsvept/Emotional Far East Music - Vindsvept - Clarity.mp3',
      'Vindsvept/Harp Ambient Music - Vindsvept - The Fae.mp3',
      'Vindsvept/Emotional Folk Music - Vindsvept - Munins Return.mp3',
    },

    condition = When.cellNameMatch(TownMatches),
  },
  {
    id = 'Vindsvept Soltheim - Moesring',
    priority = PlaylistPriority.Region,
    randomize = true,

    tracks = {
      'Vindsvept/Orchestral Music - Vindsvept - Bringer of Rain.mp3',
      'Vindsvept/Emotional Folk Music - Vindsvept - Hugins Flight.mp3',
      'Vindsvept/Emotional Folk Music - Vindsvept - Munins Return.mp3',
      'Vindsvept/Emotional Folk Music - Vindsvept - Reverie.mp3',
      'Vindsvept/Folk Music - Vindsvept - What Lies Beyond.mp3',
    },

    condition = When.region { 'moesring mountains region' },
  },
  {
    id = 'Vindsvept Solstheim/Hirstaang',
    priority = PlaylistPriority.Region,
    randomize = true,

    tracks = {
      'Vindsvept/Relaxing Folk Music - Vindsvept - Frozen in Time.mp3',
      'Vindsvept/Celtic Folk Music - Vindsvept - Nightfall.mp3',
      'Vindsvept/Harp Ambient Music - Vindsvept - The Fae.mp3',
      'Vindsvept/Emotional Folk Music - Vindsvept - Reverie.mp3',
      'Vindsvept/Folk Music - Vindsvept - What Lies Beyond.mp3',
    },

    condition = When.region { 'hirstaang forest region' },
  },
  {
    id = 'Vindsvept Solstheim/Isinfier Plains',
    priority = PlaylistPriority.Region,
    randomize = true,

    tracks = {
      'Vindsvept/Emotional Folk Music - Vindsvept - Wayworn.mp3',
      'Vindsvept/Emotional Folk Music - Vindsvept - Hugins Flight.mp3',
      'Vindsvept/Emotional Folk Music - Vindsvept - Munins Return.mp3',
      'Vindsvept/Emotional Folk Music - Vindsvept - Reverie.mp3',
      'Vindsvept/Folk Music - Vindsvept - What Lies Beyond.mp3',
    },

    condition = When.region { 'isinfier plains region' },
  },
  {
    id = 'Vindsvept Solstheim/Felsaad Coast',
    priority = PlaylistPriority.Region,
    randomize = true,

    tracks = {
      'Vindsvept/Celtic Folk Music - Vindsvept - Lake of Light.mp3',
      'Vindsvept/Celtic Folk Music - Vindsvept - Nightfall.mp3',
      'Vindsvept/Harp Ambient Music - Vindsvept - The Fae.mp3',
      'Vindsvept/Emotional Folk Music - Vindsvept - Reverie.mp3',
      'Vindsvept/Folk Music - Vindsvept - What Lies Beyond.mp3',
    },

    condition = When.region(FelsaadRegions),
  },
}
