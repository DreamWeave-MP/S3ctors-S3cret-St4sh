---@omw-context none

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_script_context%.lua$' or '.'

package.path = root .. '/content/h3lp_yours3lf/?.lua;' .. package.path

local StrFormat = string.format

local builtInInterfaces
package.preload['openmw.interfaces'] = function() return builtInInterfaces end

---@param interfaces table<string, table> What the engine's own scripts registered before this one.
---@param hasSelf boolean Whether the context has `openmw.self`.
---@return ScriptContextTypes context
---@return ScriptContext scriptContext
local function contextOf(interfaces, hasSelf)
  builtInInterfaces = interfaces
  package.loaded['openmw.interfaces'] = nil
  package.loaded['openmw.self'] = nil
  package.loaded['scripts.s3.scriptContext'] = nil
  package.preload['openmw.self'] = hasSelf and function() return {} end or nil

  local ScriptContext = require 'scripts.s3.scriptContext'
  return ScriptContext.get(), ScriptContext
end

-- The interfaces each context's built-in scripts register, from builtin.omwscripts.
local Cases = {
  { name = 'an NPC', interfaces = { AI = {}, Combat = {} }, hasSelf = true, expected = 'Local' },
  { name = 'a barrel', interfaces = {}, hasSelf = true, expected = 'Local' },
  { name = 'the player', interfaces = { MWUI = {}, UI = {} }, hasSelf = true, expected = 'Player' },
  {
    name = 'a global script',
    interfaces = { Activation = {} },
    hasSelf = false,
    expected = 'Global',
  },
  { name = 'a menu script', interfaces = { MWUI = {} }, hasSelf = false, expected = 'Menu' },
  { name = 'a load script', interfaces = {}, hasSelf = false, expected = 'Load' },
}

for index = 1, #Cases do
  local case = Cases[index]
  local context, ScriptContext = contextOf(case.interfaces, case.hasSelf)

  assert(
    context == ScriptContext.Types[case.expected],
    StrFormat('%s runs in the %s context', case.name, case.expected)
  )
end

print 'H3UI script context tests passed'
