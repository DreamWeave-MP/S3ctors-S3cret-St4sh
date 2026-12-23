---@omw-context none

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_settings_integration%.lua$' or '.'

package.path = root .. '/content/h3lp_yours3lf/?.lua;' .. package.path

local GetMetatable, NewProxy, PCall, StrFind, StrFormat, ToString, Type =
  getmetatable, newproxy, pcall, string.find, string.format, tostring, type

package.preload['openmw.async'] = function()
  return { callback = function(_, fn) return fn end }
end

package.preload['openmw.input'] = function()
  return { isMouseButtonPressed = function() return false end }
end

package.preload['openmw.ui'] = function()
  -- Content as the engine gives it: by position, by a child's name, and with add and indexOf.
  local function content(value)
    local function find(key)
      for index = 1, #value do
        local child = value[index]
        if child == key or (Type(child) == 'table' and child.name == key) then return index end
      end
    end

    local methods = {
      add = function(_, child) value[#value + 1] = child end,
      indexOf = function(_, key) return find(key) end,
    }

    local proxy = NewProxy(true)
    local metatable = GetMetatable(proxy)
    metatable.__index = function(_, key)
      if Type(key) == 'number' then return value[key] end
      if methods[key] then return methods[key] end
      local index = find(key)
      return index and value[index] or nil
    end
    metatable.__newindex = function(_, key, child)
      local index = Type(key) == 'number' and key or find(key)
      if child == nil then
        if index then table.remove(value, index) end
      elseif index then
        value[index] = child
      else
        value[#value + 1] = child
      end
    end
    metatable.__len = function() return #value end
    return proxy
  end

  return {
    content = content,
    layers = { indexOf = function() return 1 end },
    screenSize = function() return { x = 1920, y = 1080 } end,
    texture = function(options) return options end,
    ALIGNMENT = { Start = 'Start', Center = 'Center', End = 'End' },
    TYPE = {
      Flex = 'Flex',
      Image = 'Image',
      Text = 'Text',
      TextEdit = 'TextEdit',
      Widget = 'Widget',
    },
  }
end

package.preload['openmw.util'] = function()
  return {
    clamp = function(value, low, high)
      if value < low then return low end
      if value > high then return high end
      return value
    end,
    color = {
      rgb = function(r, g, b) return { r = r, g = g, b = b } end,
      rgba = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end,
    },
    vector2 = function(x, y) return { x = x, y = y } end,
  }
end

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
    type = 'Widget',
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
    texture = function(value) return { art = value } end,
  }
end

package.preload['openmw.core'] = function()
  return {
    l10n = function(context)
      return function(key) return StrFormat('%s:%s', context, key) end
    end,
  }
end

local values, subscribers, writes = {}, {}, {}
package.preload['openmw.storage'] = function()
  local section = {
    get = function(_, key) return values[key] end,
    set = function(_, key, value)
      writes[#writes + 1] = StrFormat('%s=%s', key, ToString(value))
      values[key] = value
      for index = 1, #subscribers do
        subscribers[index]('SettingsTest', key)
      end
    end,
    subscribe = function(_, callback) subscribers[#subscribers + 1] = callback end,
  }
  return { playerSection = function() return section end }
end

local adapters = require 'scripts.h3.ui.components'
local newFocusManager = require 'scripts.h3.ui.focusManager'
local newRegistry = require 'scripts.h3.ui.registry'
local newResolver = require 'scripts.h3.ui.resolver'
local newScope = require 'scripts.h3.ui.scope'
local recipes = require 'scripts.h3.ui.recipes.init'
local themeModule = require 'scripts.h3.ui.theme'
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
  values, writes = { on = true, low = 10, volume = 0.25, mode = 'loud', label = 'hello' }, {}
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
  values, writes = { on = true, low = 10, volume = 0.25, mode = 'loud', label = 'hello' }, {}
  local element, _, surface = mount()

  assertEqual(surface.intent 'down', true, 'focus enters the page')
  local first = surface.focused()
  assertEqual(first and first.name, 'reset_group', 'at the group\'s button, the first control')

  surface.intent 'down'
  local toggle = surface.focused()
  assert(toggle and toggle ~= first, 'Down moves on to the first field')
  assertEqual(surface.intent 'activate', true, 'Activate uses the focused control')
  assertEqual(writes[1], 'on=false', 'and a toggle writes its new value')

  -- The page hears of its own write and redraws what leans on the toggle.
  focus.flush()
  require('scripts.h3.ui.updateQueue').flush()
  assert(element.updates >= 1, 'the Element is redrawn')
  local low = find(element.layout, 'field_SettingsTest_low')
  assertEqual(find(low, 'reset_field'), nil, 'a field the toggle switched off lost its button')
end

local function testAChangeMadeElsewhereReachesTheMountedPage()
  values, writes = { on = true, low = 10, volume = 0.25, mode = 'loud', label = 'hello' }, {}
  local element = mount()
  local before = find(element.layout, 'field_SettingsTest_label')

  values.label = 'changed'
  subscribers[1]('SettingsTest', 'label')
  require('scripts.h3.ui.updateQueue').flush()

  local after = find(element.layout, 'field_SettingsTest_label')
  assert(after and after ~= before, 'the row is a new layout')
  assertEqual(element.updates, 1, 'and the Element is redrawn once')
  assertEqual(#writes, 0, 'with nothing written back')
end

---@param layout table
---@return table?
local function editBox(layout)
  if layout.type == 'TextEdit' then return layout end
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
  values, writes = { on = true, low = 10, volume = 0.25, mode = 'loud', label = 'hello' }, {}
  local element = mount()
  local box = editBox(find(element.layout, 'field_SettingsTest_label'))
  assert(box, 'the field holds a text box')

  box.events.textChanged('hello there', box)
  assertEqual(#writes, 0, 'nothing is written while typing')
  box.events.focusLoss(nil, box)
  assertEqual(writes[1], 'label=hello there', 'what was typed is written when editing ends')
end

testThePageIsBuiltFromTheShippedComponents()
testANumberOnAStepHasNoDigitsOfItsOwn()
testTypedTextIsStoredWhenEditingEnds()
testFocusWalksTheControlsAndActivateChangesOne()
testAChangeMadeElsewhereReachesTheMountedPage()

print 'H3UI settings integration tests passed'
