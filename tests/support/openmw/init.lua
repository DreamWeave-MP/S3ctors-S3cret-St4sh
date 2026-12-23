---@omw-context none

---The engine's Lua packages for a test or a tool that runs with no game. They have what H3UI reads
---and what the engine documents, and raise on anything else.
---@module 'support.openmw.init'

local newAsync = require 'support.openmw.async'
local newCore = require 'support.openmw.core'
local newGame = require 'support.openmw.game'
local newInput = require 'support.openmw.input'
local newStorage = require 'support.openmw.storage'
local newUi = require 'support.openmw.ui'
local newVfs = require 'support.openmw.vfs'
local userdata = require 'support.openmw.userdata'
local util = require 'support.openmw.util'

local Next = next

---@class OpenMWStandIn.Options
---@field core? OpenMWStandIn.CoreOptions
---@field files? table<string, boolean> The files the VFS has.
---@field interfaces? table<string, table>
---@field packages? table<string, table> Packages this test has its own of.
---@field settings? table<string, table> What the player's storage sections hold.
---@field ui? OpenMWStandIn.UiOptions
---@field world? table From support.openmw.world, for a test that needs a player.

---@class OpenMWStandIn
---@field interfaces table<string, table>
---@field packages table<string, table>
---@field pressed { mouse: table<integer, boolean> }
---@field source fun(value: any): table? What an engine object, such as a texture, was made from.
---@field stored table<string, table>
---@field timers { due: function[], run: fun() }
---@field typeName fun(value: any): string? The engine type of a value the stand-in made.
---@field writes string[] What was written to storage, as section.key=value.
---@field ui { created: table[], destroyed: table<table, boolean>, elements: table[], messages: string[], pages: table[], updates: table } `elements` are the ones not destroyed.

---Put the packages where `require` finds them.
---@param options? OpenMWStandIn.Options
---@return OpenMWStandIn
local function install(options)
  options = options or {}
  local world, coreOptions = options.world, options.core or {}
  if world then
    coreOptions = { gmst = world.gmst, l10n = world.l10n, members = world.core }
    for key, value in Next, options.core or {} do
      coreOptions[key] = value
    end
  end

  local async, timers = newAsync()
  local input, pressed = newInput()
  local storage, stored, writes = newStorage(options.settings)
  local ui, record = newUi(options.ui)
  local interfaces = options.interfaces or {}

  local packages = {
    ['openmw.async'] = async,
    ['openmw.core'] = newCore(coreOptions),
    ['openmw.input'] = input,
    ['openmw.interfaces'] = interfaces,
    ['openmw.storage'] = storage,
    ['openmw.ui'] = ui,
    ['openmw.util'] = util,
    ['openmw.vfs'] = newVfs(options.files),
  }
  for name, value in Next, newGame() do
    packages[name] = value
  end
  if world then
    packages['openmw.self'] = world.self
    packages['openmw.types'] = world.types
    packages['openmw_aux.calendar'] = world.calendar
  end

  for name, value in Next, options.packages or {} do
    packages[name] = value
  end

  for name, value in Next, packages do
    package.loaded[name] = nil
    package.preload[name] = function() return value end
  end

  return {
    interfaces = interfaces,
    packages = packages,
    pressed = pressed,
    source = userdata.payload,
    stored = stored,
    timers = timers,
    typeName = userdata.typeName,
    ui = record,
    writes = writes,
  }
end

return install
