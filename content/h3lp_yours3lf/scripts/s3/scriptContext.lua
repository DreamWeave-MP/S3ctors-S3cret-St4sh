---@omw-context all

---@diagnostic disable-next-line: undefined-global
local I = require 'openmw.interfaces'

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

-- Built-in scripts start before any mod's, so their interfaces tell the contexts apart.
-- A failed require is slow, and this runs once for every object, so only load scripts get to one.
if I.AI then -- NPCs and creatures
  context = Types.Local
elseif I.UI then -- must come before MWUI, which players have too
  context = Types.Player
elseif I.Activation then
  context = Types.Global
elseif I.MWUI then
  context = Types.Menu
elseif pcall(require, 'openmw.self') then -- containers, doors, items: no built-in interfaces
  context = Types.Local
else
  context = Types.Load
end

--- Describes the context in which the script is currently running using the attached enum
---@return ScriptContextTypes
function ScriptContext.get() return context end

return ScriptContext
