---@omw-context none

---The packages only a running game's own scripts read: what is near the player, and the debug tools.
---@module 'support.openmw.game'

local userdata = require 'support.openmw.userdata'

local Error, Type = error, type

---@param layout any
local function deepDestroy(layout)
  if Type(layout) == 'userdata' then
    deepDestroy(layout.layout)
    layout:destroy()
    return
  end
  if layout.content then
    for index = 1, #layout.content do
      deepDestroy(layout.content[index])
    end
  end
end

---@return table<string, table> packages
return function()
  return {
    ['openmw.debug'] = userdata.package('openmw.debug', {
      reloadLua = function() Error('the stand-in cannot reload Lua', 2) end,
    }),
    ['openmw.nearby'] = userdata.package('openmw.nearby', { actors = {}, containers = {} }),
    ['openmw_aux.ui'] = userdata.package('openmw_aux.ui', { deepDestroy = deepDestroy }),
  }
end
