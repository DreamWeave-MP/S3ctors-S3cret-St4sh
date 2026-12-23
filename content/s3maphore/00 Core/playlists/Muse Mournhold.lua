---@omw-context player

---@type CellMatchPatterns
local MournholdMatches = {
  allowed = { 'mournhold' },
  disallowed = { 'old mournhold' },
}

---@type S3maphorePlaylist[]
return {
  {
    id = 'ms/cell/mournhold',
    priority = PlaylistPriority.City,
    randomize = true,
    condition = When.all {
      When.isInCombat(false),
      When.cellNameMatch(MournholdMatches),
    },
  },
}
