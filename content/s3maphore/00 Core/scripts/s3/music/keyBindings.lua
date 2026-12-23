---@module 'doc.s3maphoreTypes'
---@omw-context menu|player

---The triggers S3maphore has, and what pulls them until the player picks something else.

local input = require 'openmw.input'

local StrFormat = string.format

---@param key string
---@param name string
---@param help string
---@param default openmw.input.KeyCode
---@return S3maphoreKeyTrigger
local function trigger(key, name, help, default)
  return {
    key = key,
    name = name,
    help = help,
    slots = {
      { id = StrFormat('%s.keyboard', key), device = 'keyboard', default = default },
      { id = StrFormat('%s.controller', key), device = 'controller' },
    },
  }
end

---@type table<'Open'|'Previous'|'Skip', S3maphoreKeyTrigger>
return {
  Open = trigger('S3maphoreOpenPlaylists', 'KeyOpen', 'KeyOpenHelp', input.KEY.F6),
  Previous = trigger('S3maphorePreviousSong', 'KeyPrevious', 'KeyPreviousHelp', input.KEY.F7),
  Skip = trigger('S3maphoreSkipSong', 'KeySkip', 'KeySkipHelp', input.KEY.F8),
}
