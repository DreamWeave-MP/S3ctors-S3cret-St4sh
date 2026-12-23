---@type IDPresenceMap
local IncarnateCells = {
  ['cavern of the incarnate'] = true,
}

---@type S3maphorePlaylist[]
return {
  {
    -- 'MUSE - Cavern of the Incarnate',
    id = 'ms/cell/incarnate',
    priority = 50,
    noInterrupt = true,
    randomize = true,

    condition = When.all {
      When.cellIsExterior(false),
      When.cellNameExact(IncarnateCells),
    },
  },
}
