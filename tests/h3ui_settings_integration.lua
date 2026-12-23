---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_settings_integration%.lua$' or '.'

package.path =
  StrFormat('%s/content/h3lp_yours3lf/?.lua;%s/tests/?.lua;%s', root, root, package.path)

local ToString, Type = tostring, type

local standIn = require 'support.openmw.init' {
  core = {
    -- A name as its context and key, so a test can tell which context resolved it.
    l10n = function(context)
      return function(key) return StrFormat('%s:%s', context, key) end
    end,
  },
}

package.preload['scripts.h3.ui.appearance'] = function()
  return {
    chrome = function(path) return path end,
    token = function(path) return path end,
  }
end

-- A frame or surface without its art: the widget, its events and whatever it holds.
local function plainFrame(options)
  local ui = require 'openmw.ui'
  return {
    type = ui.TYPE.Widget,
    name = options.name,
    props = options.props,
    external = options.external,
    events = options.events,
    userData = options.userData,
    content = ui.content(options.content or {}),
  }
end

package.preload['scripts.h3.ui.surface'] = function() return { build = plainFrame } end

package.preload['scripts.h3.ui.chrome'] = function()
  return {
    frame = plainFrame,
    texture = function(value) return { path = value } end,
  }
end

local writes = standIn.writes
local adapters = require 'scripts.h3.ui.components'
local newFocusManager = require 'scripts.h3.ui.focusManager'
local newRegistry = require 'scripts.h3.ui.registry'
local newResolver = require 'scripts.h3.ui.resolver'
local newScope = require 'scripts.h3.ui.scope'
local recipes = require 'scripts.h3.ui.recipes.init'
local storage = require 'openmw.storage'
local themeModule = require 'scripts.h3.ui.theme'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, ToString(expected), ToString(actual)), 2)
  end
end

-- H3UI as its facade assembles it, with every shipped component and recipe and a theme that
-- styles nothing.
local registry = newRegistry(adapters)
local publicComponents = registry.publicComponents()
local theme = themeModule.new({
  name = 'plain',
  tokens = {
    color = { disabled = 'disabled' },
    spacing = { sm = 4 },
    textSize = { normal = 16, header = 18 },
  },
  rules = {},
}, registry)
local focus = newFocusManager(registry)
local environment = {
  resolveTheme = function() return theme end,
  recipes = recipes,
  resolver = newResolver(registry, publicComponents),
  registry = registry,
  focus = focus,
  publicComponents = publicComponents,
}

local function group()
  return {
    key = 'SettingsTest',
    l10n = 'Test',
    name = 'group',
    description = 'group_about',
    fields = {
      { key = 'on', kind = 'toggle', name = 'on_name', description = 'on_about', default = true },
      {
        key = 'low',
        kind = 'numberInput',
        name = 'low_name',
        default = 0,
        min = 0,
        max = 119,
        integer = true,
        enabledBy = 'on',
      },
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

local Section = storage.playerSection 'SettingsTest'

-- What every test starts from.
local function store()
  Section:reset { on = true, low = 10, volume = 0.25, mode = 'loud', label = 'hello' }
  for index = #writes, 1, -1 do
    writes[index] = nil
  end
end

-- A page mounted as a registered page is: one Element, a scope that redraws it, a surface.
local function mount()
  local element = { updates = 0 }
  element.update = function() element.updates = element.updates + 1 end
  local scope = newScope({ element = function() return element end }, environment, nil, nil, false)
  element.layout = scope.settingsPage { groups = { group() }, size = util.vector2(600, 200) }
  local surface = scope.surface()

  return element, scope, surface
end

---@param layout table
---@param name string
---@return table?
local function find(layout, name)
  if layout.name == name then return layout end
  local content = layout.content
  for index = 1, content and #content or 0 do
    local child = content[index]
    if Type(child) == 'table' then
      local found = find(child, name)
      if found then return found end
    end
  end
  return nil
end

local function testThePageIsBuiltFromTheShippedComponents()
  store()
  local element = mount()
  local page = element.layout

  assertEqual(Type(page), 'table', 'the page is a layout')
  assertEqual(page.props.size.x, 600, 'of the size asked for')
  for _, key in next, { 'on', 'low', 'volume', 'mode', 'label' } do
    local field = find(page, StrFormat('field_SettingsTest_%s', key))
    assert(field, StrFormat('the page has no row for %s', key))
    assert(find(field, key), StrFormat('the row for %s holds no field', key))
    assertEqual(
      find(field, 'reset_field') ~= nil,
      key ~= 'on',
      StrFormat('%s has a button to put it back when it was changed', key)
    )
  end
  assert(find(page, 'group_SettingsTest'), 'the group has a heading')
  assert(find(page, 'reset_group'), 'with a button to put the group back')
  assertEqual(#writes, 0, 'building a page writes nothing')
end

local function testFocusWalksTheControlsAndActivateChangesOne()
  store()
  local element, _, surface = mount()

  assertEqual(surface.intent 'down', true, 'focus enters the page')
  local first = surface.focused()
  assertEqual(first and first.name, 'reset_group', 'at the group\'s button, the first control')

  surface.intent 'down'
  local toggle = surface.focused()
  assert(toggle and toggle ~= first, 'Down moves on to the first field')
  assertEqual(surface.intent 'activate', true, 'Activate uses the focused control')
  assertEqual(writes[1], 'SettingsTest.on=false', 'and a toggle writes its new value')

  -- The page hears of its own write and redraws what leans on the toggle.
  focus.flush()
  require('scripts.h3.ui.updateQueue').flush()
  assert(element.updates >= 1, 'the Element is redrawn')
  local low = find(element.layout, 'field_SettingsTest_low')
  assertEqual(find(low, 'reset_field'), nil, 'a field the toggle switched off lost its button')
end

local function testAChangeMadeElsewhereReachesTheMountedPage()
  store()
  local element = mount()
  local before = find(element.layout, 'field_SettingsTest_label')

  Section:set('label', 'changed')
  writes[1] = nil
  require('scripts.h3.ui.updateQueue').flush()

  local after = find(element.layout, 'field_SettingsTest_label')
  assert(after and after ~= before, 'the row is a new layout')
  assertEqual(element.updates, 1, 'and the Element is redrawn once')
  assertEqual(#writes, 0, 'with nothing written back')
end

---@param layout table
---@return table?
local function editBox(layout)
  if layout.type == ui.TYPE.TextEdit then return layout end
  local content = layout.content
  for index = 1, content and #content or 0 do
    local found = Type(content[index]) == 'table' and editBox(content[index])
    if found then return found end
  end
end

local function testANumberOnAStepHasNoDigitsOfItsOwn()
  local _, scope = mount()
  local box = scope.numberInput { value = 0.84, min = 0, max = 1, step = 0.05 }
  -- 17 steps of 0.05 come to 0.8500000000000001.
  assertEqual(box.props.text, '0.85', 'the nearest step is shown as it would be written')
end

local function testTypedTextIsStoredWhenEditingEnds()
  store()
  local element = mount()
  local box = editBox(find(element.layout, 'field_SettingsTest_label'))
  assert(box, 'the field holds a text box')

  box.events.textChanged('hello there', box)
  assertEqual(#writes, 0, 'nothing is written while typing')
  box.events.focusLoss(nil, box)
  assertEqual(
    writes[1],
    'SettingsTest.label=hello there',
    'what was typed is written when editing ends'
  )
end

testThePageIsBuiltFromTheShippedComponents()
testANumberOnAStepHasNoDigitsOfItsOwn()
testTypedTextIsStoredWhenEditingEnds()
testFocusWalksTheControlsAndActivateChangesOne()
testAChangeMadeElsewhereReachesTheMountedPage()

print 'H3UI settings integration tests passed'
