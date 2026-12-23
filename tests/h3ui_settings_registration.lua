---@omw-context none

local StrFind, StrFormat = string.find, string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_settings_registration%.lua$' or '.'

package.path = StrFormat('%s/content/h3lp_yours3lf/?.lua;%s', root, package.path)

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual)), 2)
  end
end

package.preload['openmw.async'] = function()
  return { callback = function(_, fn) return fn end }
end

package.preload['openmw.core'] = function()
  return {
    l10n = function(context)
      return function(key) return StrFormat('%s:%s', context, key) end
    end,
  }
end

-- The engine's settings interface, as far as a registration goes: a section can be registered
-- once, and a menu script's groups must outlive a save.
local engineGroups, enginePages = {}, {}
package.preload['openmw.interfaces'] = function()
  return {
    Settings = {
      registerGroup = function(options)
        if not options.permanentStorage then
          error 'Menu scripts are only allowed to register setting groups with permanentStorage = true'
        end
        for index = 1, #engineGroups do
          if engineGroups[index].key == options.key then
            error(StrFormat('Group with key %s was already registered', options.key))
          end
        end
        engineGroups[#engineGroups + 1] = options
      end,
      registerPage = function(options) enginePages[#enginePages + 1] = options end,
    },
  }
end

package.preload['openmw.util'] = function()
  return { vector2 = function(x, y) return { x = x, y = y } end }
end

local created, destroyed, listed = {}, 0, {}
-- The screen, as the interface's layers report it.
local screen = { x = 1920, y = 1080 }
package.preload['openmw.ui'] = function()
  return {
    layers = { { name = 'HUD', size = { x = 1, y = 1 } }, { name = 'Windows', size = screen } },
    create = function(layout)
      local element = { layout = layout }
      element.destroy = function() destroyed = destroyed + 1 end
      element.update = function() element.updated = (element.updated or 0) + 1 end
      created[#created + 1] = element
      return element
    end,
    registerSettingsPage = function(options) listed[#listed + 1] = options end,
    removeSettingsPage = function(options)
      for index = 1, #listed do
        if listed[index] == options then return table.remove(listed, index) end
      end
      error 'removed a page that was not listed'
    end,
  }
end

local theme = {}
package.preload['scripts.h3.ui.appearance'] = function()
  return { current = function() return theme end }
end

-- H3UI as far as a page goes: a scope that builds the page and hands out one surface.
local surfaces = {}
package.preload['scripts.h3.ui'] = function()
  return {
    scope = function(options)
      return {
        element = options.element,
        settingsPage = function(spec) return { page = spec } end,
        surface = function(given)
          local surface = { open = true, refreshed = 0, onFocus = given.onFocus }
          surface.isOpen = function() return surface.open end
          surface.close = function() surface.open = false end
          surface.refresh = function() surface.refreshed = surface.refreshed + 1 end
          surfaces[#surfaces + 1] = surface
          return {
            close = surface.close,
            isOpen = surface.isOpen,
            open = function() surface.open = true end,
            refresh = surface.refresh,
          }
        end,
      }
    end,
  }
end

local description = require 'scripts.h3.settingsPage.description'
local pages = require 'scripts.h3.settingsPage.pages'

---@param key string
---@return table
local function group(key)
  return {
    key = key,
    l10n = 'Test',
    name = 'group',
    description = 'group_about',
    fields = {
      { key = 'on', kind = 'toggle', name = 'on_name', description = 'on_about', default = true },
      {
        key = 'count',
        kind = 'numberInput',
        name = 'count_name',
        default = 3,
        min = 0,
        max = 10,
        integer = true,
      },
      { key = 'open', kind = 'numberInput', name = 'open_name', default = 1.5 },
      { key = 'volume', kind = 'slider', name = 'volume_name', default = 0.5, min = 0, max = 1 },
      {
        key = 'mode',
        kind = 'selector',
        name = 'mode_name',
        default = 'calm',
        options = { 'calm', 'loud' },
      },
      { key = 'label', kind = 'textInput', name = 'label_name', default = 'x' },
    },
  }
end

---@param options table
---@param fragment string
---@param message string
local function assertRefused(options, fragment, message)
  local ok, problem = pcall(pages.register, options)
  assertEqual(ok, false, message)
  if not StrFind(problem, fragment, 1, true) then
    error(StrFormat('%s: the message does not say %q: %s', message, fragment, problem), 2)
  end
end

local function testADescribedGroupIsTheEnginesGroup()
  local engine = description.engineGroup(description.describe(group 'SettingsTest'), 'Test', 2)

  assertEqual(engine.key, 'SettingsTest', 'the same section')
  assertEqual(engine.page, 'Test', 'on the page named')
  assertEqual(engine.order, 2, 'in the order given')
  assertEqual(engine.l10n, 'Test', 'the same context')
  assertEqual(engine.name, 'group', 'the same name')
  assertEqual(engine.description, 'group_about', 'the same description')
  assertEqual(engine.permanentStorage, true, 'stored for as long')
  assertEqual(#engine.settings, 6, 'every field')

  local on, count, open, volume, mode, label = unpack(engine.settings)
  assertEqual(on.renderer, 'checkbox', 'a toggle is a checkbox')
  assertEqual(on.default, true, 'with the same default')
  assertEqual(on.name, 'on_name', 'the same name')
  assertEqual(on.description, 'on_about', 'the same description')
  assertEqual(on.argument, nil, 'and nothing more')

  assertEqual(count.renderer, 'number', 'a number field is a number')
  assertEqual(count.argument.min, 0, 'with its lower limit')
  assertEqual(count.argument.max, 10, 'its upper limit')
  assertEqual(count.argument.integer, true, 'and whether it is whole')
  assertEqual(open.argument.min, nil, 'a number without limits has none')
  assertEqual(open.argument.max, nil, 'at either end')
  assertEqual(open.argument.integer, false, 'and may be a fraction')
  assertEqual(volume.renderer, 'number', 'a slider is a number to the engine')

  assertEqual(mode.renderer, 'select', 'a selector is a select')
  assertEqual(table.concat(mode.argument.items, ','), 'calm,loud', 'over the same options')
  assertEqual(mode.argument.l10n, 'Test', 'named in the same context')
  assertEqual(label.renderer, 'textLine', 'text is a line of text')
end

local function testAPageRegistersItsGroupsAndItself()
  pages.register {
    key = 'Test',
    l10n = 'Test',
    name = 'page',
    searchHints = 'test words',
    groups = { group 'SettingsTest', description.describe(group 'SettingsOther') },
  }

  assertEqual(#engineGroups, 2, 'each group goes to the engine')
  assertEqual(engineGroups[1].key, 'SettingsTest', 'in the order given')
  assertEqual(engineGroups[1].order, 0, 'first')
  assertEqual(engineGroups[2].order, 1, 'then second')
  assertEqual(engineGroups[2].page, 'Test', 'under the page\'s key')
  assertEqual(#enginePages, 0, 'the engine draws no page of its own unless asked')

  assertEqual(#listed, 1, 'one page is listed')
  assertEqual(listed[1].name, 'Test:page', 'under its name')
  assertEqual(listed[1].searchHints, 'test words', 'with its search words')
  assertEqual(listed[1].element, created[1], 'drawn by the element made for it')

  local spec = created[1].layout.page
  assertEqual(#spec.groups, 2, 'the page shows both groups')
  -- Four fifths of the screen are the window; 370 pixels across and 150 down are not the page's.
  assertEqual(spec.size.x, 1166, 'as wide as the options window leaves it')
  assertEqual(spec.size.y, 714, 'and as tall')
  assertEqual(description.isDescribed(spec.groups[1]), true, 'checked')
  assertEqual(
    spec.events,
    spec.controlEvents,
    'the frame and every control say when the pointer is on them'
  )

  assertEqual(surfaces[1].open, false, 'the page takes no intents until the pointer is on it')
  spec.events.focusGain()
  assertEqual(surfaces[1].open, true, 'it does once the pointer arrives')
  spec.events.focusLoss()
  assertEqual(surfaces[1].open, false, 'and stops when it leaves')

  local followed
  spec.followFocus(function(layout) followed = layout end)
  local control = {}
  surfaces[1].onFocus(control)
  assertEqual(followed, control, 'the page hears which control has focus')
end

local function testAGameStartReplacesEveryPage()
  local before = listed[1]
  surfaces[1].open = true

  pages.onStateChanged()

  assertEqual(destroyed, 1, 'the old element is destroyed')
  assertEqual(#listed, 1, 'one page is still listed')
  assert(listed[1] ~= before, 'and it is a new one')
  assertEqual(listed[1].element, created[2], 'drawn by a new element')
  assertEqual(surfaces[1].open, false, 'the surface is closed')
  assertEqual(surfaces[1].refreshed, 1, 'and looks for its focus again')
  assertEqual(#engineGroups, 2, 'the groups are not registered again')
end

local function testAScreenThatChangesSizeResizesEveryPage()
  screen.x, screen.y = 1280, 720
  local made, shown = #created, #listed
  local element = listed[1].element
  local before = element.layout

  pages.onViewportResized(1280, 720)

  assertEqual(#created, made, 'no element is made: the window may be showing the one it has')
  assertEqual(#listed, shown, 'and no page leaves the list')
  assert(element.layout ~= before, 'the page is laid out again')
  assertEqual(element.updated, 1, 'and drawn again')
  local spec = element.layout.page
  assertEqual(spec.size.x, 1024 - 370, 'as wide as the window leaves it now')
  assertEqual(spec.size.y, 576 - 150, 'and as tall')
  screen.x, screen.y = 1920, 1080
end

local function testAPageFollowsTheThemeAndKeepsItsPlace()
  local element = listed[1].element
  local drawn = element.layout
  drawn.page.onScroll(240)

  pages.onFrame()
  assertEqual(element.layout, drawn, 'nothing is drawn again while the theme stays')

  theme = {}
  pages.onFrame()
  assert(element.layout ~= drawn, 'a new theme lays the page out again')
  assertEqual(element.layout.page.offset, 240, 'where the player had scrolled to')

  drawn = element.layout
  pages.onFrame()
  assertEqual(element.layout, drawn, 'once')
end

local function testAGroupTheEngineHasNothingToStoreForStaysOurs()
  local groups = #engineGroups
  pages.register {
    key = 'Keys',
    l10n = 'Test',
    name = 'keys',
    minWidth = 1200,
    enginePage = 'keys_engine',
    groups = {
      {
        key = 'SettingsKeys',
        l10n = 'Test',
        name = 'group',
        fields = {
          { key = 'jump', kind = 'custom', name = 'jump', width = 90, build = function() end },
        },
      },
    },
  }

  assertEqual(#engineGroups, groups, 'the engine is given no empty group')
  assertEqual(enginePages[#enginePages].name, 'keys_engine', 'its page may have its own name')
  assertEqual(listed[#listed].name, 'Test:keys', 'beside ours')
  assertEqual(
    listed[#listed].element.layout.page.size.x,
    1200,
    'and a page is as wide as it has to be'
  )
end

local function testMistakesAreRefused()
  assertRefused(nil, 'options must be a table', 'no options')
  assertRefused({ l10n = 'Test', name = 'page', groups = {} }, 'has no key', 'no key')
  assertRefused({ key = 'Other', name = 'page', groups = {} }, 'Other: no l10n', 'no context')
  assertRefused({ key = 'Other', l10n = 'Test', groups = {} }, 'Other: no name', 'no name')
  assertRefused({ key = 'Other', l10n = 'Test', name = 'page' }, 'Other: no groups', 'no groups')
  assertRefused(
    { key = 'Test', l10n = 'Test', name = 'page', groups = { group 'SettingsThird' } },
    'page Test is registered already',
    'a page registered twice'
  )
  assertRefused(
    { key = 'Other', l10n = 'Test', name = 'page', groups = { group 'SettingsTest' } },
    'page Other: group SettingsTest: ',
    'a section another page has registered'
  )
  assertEqual(#listed, 1, 'a refused page is not listed')

  local saved = group 'SettingsSaved'
  saved.permanentStorage = false
  assertRefused(
    { key = 'Other', l10n = 'Test', name = 'page', groups = { saved } },
    'permanentStorage = true',
    'a group stored with the save, which a menu script cannot register'
  )
end

local function testTheEngineCanDrawAPageToo()
  pages.register {
    key = 'Both',
    l10n = 'Test',
    name = 'both',
    description = 'both_about',
    enginePage = true,
    groups = { group 'SettingsBoth' },
  }

  assertEqual(#enginePages, 1, 'the engine is given the page')
  assertEqual(enginePages[1].key, 'Both', 'under the same key as its groups')
  assertEqual(enginePages[1].description, 'both_about', 'with its description')
  assertEqual(#listed, 2, 'beside the H3UI page')
end

testADescribedGroupIsTheEnginesGroup()
testAPageRegistersItsGroupsAndItself()
testAGameStartReplacesEveryPage()
testMistakesAreRefused()
testTheEngineCanDrawAPageToo()
testAScreenThatChangesSizeResizesEveryPage()
testAPageFollowsTheThemeAndKeepsItsPlace()
testAGroupTheEngineHasNothingToStoreForStaysOurs()

print 'H3UI settings registration tests passed'
