---@omw-context all
-- Reads functions that some contexts lack on purpose, to find out which context this is.
---@diagnostic disable: undefined-global

local storage = require 'openmw.storage'

---@class ScriptContext
local ScriptContext = {
  ---@enum ScriptContextTypes
  Types = {
    Local = 1,
    Global = 2,
    Player = 3,
    Menu = 4,
    Load = 5,
  },
}

local Types = ScriptContext.Types
local context

-- Each context gets storage with different functions. Local comes first: this runs once for every
-- object, and nearly all of them are local.
if not storage.playerSection then
  context = storage.allGlobalSections and Types.Global or Types.Local
elseif not storage.globalSection then
  context = Types.Load
else
  local I = require 'openmw.interfaces'

  context = I.UI and Types.Player or Types.Menu
end

--- Describes the context in which the script is currently running using the attached enum
---@return ScriptContextTypes
function ScriptContext.get() return context end

return ScriptContext
