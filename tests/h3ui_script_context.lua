---@omw-context none

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_script_context%.lua$' or '.'

package.path = root .. '/content/h3lp_yours3lf/?.lua;' .. package.path

local StrFormat = string.format

local builtInInterfaces, storagePackage
package.preload['openmw.interfaces'] = function() return builtInInterfaces end
package.preload['openmw.storage'] = function() return storagePackage end

local function available() end

-- What each context finds in `openmw.storage`, from the engine's storage bindings.
local Storage = {
  Local = { globalSection = available },
  Global = { allGlobalSections = available, globalSection = available },
  Player = { allPlayerSections = available, globalSection = available, playerSection = available },
  Menu = { allPlayerSections = available, globalSection = available, playerSection = available },
  Load = { playerSection = available },
}

for expected, functions in next, Storage do
  storagePackage = functions
  builtInInterfaces = expected == 'Player' and { MWUI = {}, UI = {} } or { MWUI = {} }
  package.loaded['openmw.interfaces'] = nil
  package.loaded['openmw.storage'] = nil
  package.loaded['scripts.s3.scriptContext'] = nil

  local ScriptContext = require 'scripts.s3.scriptContext'
  assert(
    ScriptContext.get() == ScriptContext.Types[expected],
    StrFormat('a script with %s storage runs in the %s context', expected, expected)
  )
end

print 'H3UI script context tests passed'
