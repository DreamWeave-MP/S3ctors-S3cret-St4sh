---@module 'doc.playlistEnv'

---@type IDPresenceMap
local SolstheimRegions = {
  ['solstheim, hirstaang forest'] = true,
  ['solstheim, brodir grove region'] = true,
  ['solstheim, thirsk'] = true,
  ['solstheim, isinfier plains'] = true,
  ['solstheim, moesring mountains'] = true,
  ['solstheim, felsaad coast region'] = true,
  ['solstheim, lake fjalding'] = true,
}

---@type S3maphorePlaylist[]
return {
  {
    id = 'ms/cell/solstheim pack',
    priority = PlaylistPriority.Region,
    randomize = true,

    condition = When.all {
      When.isInCombat(false),
      When.region(SolstheimRegions),
    },
  },
}
