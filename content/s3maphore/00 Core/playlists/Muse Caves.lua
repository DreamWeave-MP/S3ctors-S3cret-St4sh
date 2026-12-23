---@omw-context player
---@module 'doc.playlistEnv'

---@type IDPresenceMap
local NoTRPlugins = {
  ['cyr_main.esm'] = true,
  ['tr_mainland.esm'] = true,
}

---@type S3maphorePlaylist[]
return {
  {
    id = 'ms/interior/cave',
    priority = PlaylistPriority.Tileset,
    randomize = true,
    condition = When.all {
      When.cellIsExterior(false),
      When.isNot(When.staticContentFile(NoTRPlugins)),
      When.objectExact(Tilesets.Cave),
    },
  },
}
