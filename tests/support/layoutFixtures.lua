---@omw-context none

---Every layout whose resolved form is kept in tests/golden, built with no game running: the
---component test fixtures as the diagnostic window shows them, and the vanilla reconstructions.
---@module 'support.layoutFixtures'

local install = require 'support.openmw.init'
local newWorld = require 'support.openmw.world'

local Error, Next, StrFormat, StrSub, TableSort, ToString =
  error, next, string.format, string.sub, table.sort, tostring

local Demos = {
  'appearanceCoverage',
  'applicationForm',
  'boundaries',
  'controlStates',
  'eventComposition',
  'inventoryPanel',
  'magicMenu',
  'relativeSizing',
  'windowGeometry',
}

---@type table<string, table> How the parity manifest opens each window, as far as a layout reads it.
local Reconstructions = {
  confirmation_dialog = {},
  container_window = { object = { recordId = 'basket' } },
  count_window = {},
  dialogue_window = { object = { recordId = 'clerk' } },
  infobox = {},
  interactive_messagebox = { opens = { buttons = { 'OK' }, text = 'Asked.' } },
  inventory_window = {},
  messagebox = { opens = { text = 'A fixed message.' } },
  spell_window = {},
  stats_window = {},
  text_input = {},
  wait_dialog = {},
}

local Themes = { 'custom', 'morrowind', 'starwind' }

-- A colour of its own for every key, so that a layout reading the wrong one shows it.
---@param keys string[]
---@return table<string, string>
local function customPalette(keys)
  local palette = {}
  for index = 1, #keys do
    palette[keys[index]] = StrFormat('%02x%02x%02x', index * 5, 255 - index * 5, index * 37 % 256)
  end
  return palette
end

---@param world table
local function populate(world)
  local types = world.types
  local shirt = { count = 1, recordId = 'shirt', type = types.Clothing }
  local sword = { count = 1, recordId = 'sparksword', type = types.Weapon }
  local ward = { cost = 12, name = 'Ward', type = 0 }

  world.basket = {
    { count = 3, recordId = 'ingred_bread', type = types.Ingredient },
    { count = 1, recordId = 'ingred_ash_yam_01', type = types.Ingredient },
  }
  world.carried = {
    { count = 31, recordId = 'gold', type = types.Miscellaneous },
    { count = 5, recordId = 'ingred_ash_yam_01', type = types.Ingredient },
    shirt,
    sword,
  }
  world.clerkTrades = true
  world.effects = { { id = 'shield' } }
  world.selectedSpell = ward
  world.sign = 'lady'
  world.spells = {
    ward,
    { cost = 0, name = 'Guardian', type = 5 },
    { cost = 5, name = 'Ash Feet', type = 0 },
  }
  world.weapon = sword
  world.worn = { [shirt] = true, [sword] = true }
end

-- Every script in the game has its own copy of H3UI's modules; a theme gets one here.
local function forgetModules()
  for name in Next, package.loaded do
    if StrSub(name, 1, 11) == 'scripts.h3.' then package.loaded[name] = nil end
  end
end

---@param theme string
---@return fun(name: string): string export The JSON of a fixture under the theme.
local function start(theme)
  forgetModules()

  local world = newWorld()
  populate(world)
  local settings = { SettingsPlayerH3UI = { theme = theme } }
  local standIn = install { settings = settings, world = world }

  local H3UI = require 'scripts.h3.ui'
  if theme == 'custom' then
    local appearance = require 'scripts.h3.ui.appearance'
    local custom = require('openmw.storage').playerSection 'SettingsPlayerH3UICustom'
    for key, value in Next, customPalette(appearance.colorKeys) do
      custom:set(key, value)
    end
  end
  standIn.interfaces.H3UI = H3UI
  H3UI.exportLayout {}
  standIn.timers.run()

  local componentTest = require 'scripts.h3.components.componentTest'
  standIn.interfaces.H3ComponentTest = componentTest.interface

  return function(name)
    if not Reconstructions[name] then return componentTest.interface.exportDemo(name) end

    local build = require('scripts.h3.parity.reconstructions')[name]
    return H3UI.encodeLayout(H3UI.exportLayout(build(Reconstructions[name])))
  end
end

---@return string[]
local function names()
  local result = {}
  for index = 1, #Demos do
    result[index] = Demos[index]
  end
  for name in Next, Reconstructions do
    result[#result + 1] = name
  end
  TableSort(result)

  return result
end

local Names, Known, KnownThemes = names(), {}, {}
for index = 1, #Names do
  Known[Names[index]] = true
end
for index = 1, #Themes do
  KnownThemes[Themes[index]] = true
end

return {
  names = Names,
  themes = Themes,
  ---@param theme string
  ---@return fun(name: string): string
  start = function(theme)
    if not KnownThemes[theme] then Error(StrFormat('unknown theme %s', ToString(theme)), 0) end
    local export = start(theme)

    return function(name)
      if not Known[name] then Error(StrFormat('unknown fixture %s', ToString(name)), 0) end
      return export(name)
    end
  end,
}
