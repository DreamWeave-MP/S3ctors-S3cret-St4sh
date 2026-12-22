---@omw-context none

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_crop_probe%.lua$' or '.'

package.path = root .. '/content/h3lp_yours3lf/?.lua;' .. package.path

local StrFind, StrFormat, ToString = string.find, string.format, tostring

local InsertKey, OtherKey = 73, 4

local log, messages, modes = {}, {}, {}
local created, destroyed, screenshots = 0, 0, 0
local canTakeScreenshot = true

local RealPrint = print
print = function(line) log[#log + 1] = ToString(line) end

package.preload['openmw.async'] = function()
  return { callback = function(_, callback) return callback end }
end

package.preload['openmw.debug'] = function()
  if not canTakeScreenshot then return {} end
  return { takeScreenshot = function() screenshots = screenshots + 1 end }
end

package.preload['openmw.input'] = function() return { KEY = { Insert = InsertKey } } end

package.preload['openmw.interfaces'] = function()
  return {
    UI = {
      setMode = function(mode, options) modes[#modes + 1] = { 'set', mode, options } end,
      removeMode = function(mode) modes[#modes + 1] = { 'remove', mode } end,
    },
  }
end

package.preload['openmw.ui'] = function()
  return {
    content = function(value) return value end,
    create = function(layout)
      created = created + 1
      return { layout = layout, destroy = function() destroyed = destroyed + 1 end }
    end,
    screenSize = function() return { x = 1920, y = 1080 } end,
    showMessage = function(text) messages[#messages + 1] = text end,
    texture = function(value) return value end,
    TYPE = { Flex = 'Flex', Image = 'Image', Text = 'Text', Widget = 'Widget' },
  }
end

package.preload['openmw.util'] = function()
  return {
    color = { rgb = function(red, green, blue) return { red, green, blue } end },
    vector2 = function(x, y) return { x = x, y = y } end,
  }
end

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, ToString(expected), ToString(actual)), 2)
  end
end

local function logged(fragment)
  local count = 0
  for index = 1, #log do
    if StrFind(log[index], fragment, 1, true) then count = count + 1 end
  end
  return count
end

local function loadProbe()
  package.loaded['scripts.h3.probes.cropping'] = nil
  package.loaded['openmw.debug'] = nil
  return require 'scripts.h3.probes.cropping'
end

local function press(probe, code) probe.engineHandlers.onKeyPress { code = code } end

local function frames(probe, count)
  for _ = 1, count do
    probe.engineHandlers.onFrame()
  end
end

local function findRoot(layouts)
  for index = 1, #layouts do
    if layouts[index].layer == 'Windows' then return layouts[index] end
  end
end

local function viewport(rootLayout, name)
  local content = rootLayout.content
  for index = 1, #content do
    if content[index].name == StrFormat('viewport%s', name) then return content[index] end
  end
  error(StrFormat('no viewport for %s', name))
end

local function overflowing(rootLayout, name)
  local child = viewport(rootLayout, name).content[2]
  return child.layout or child
end

local function move(layout, x, y) layout.events.mouseMove { offset = { x = x, y = y } } end

local function testProbe()
  local layouts = {}
  local uiMock = require 'openmw.ui'
  local create = uiMock.create
  uiMock.create = function(layout)
    layouts[#layouts + 1] = layout
    return create(layout)
  end

  local probe = loadProbe()
  assertEqual(probe.interfaceName, 'H3UICropProbe', 'interface name')
  assertEqual(probe.interface.isVisible(), false, 'hidden at load')
  assertEqual(created, 0, 'nothing built at load')

  press(probe, OtherKey)
  assertEqual(probe.interface.isVisible(), false, 'another key does nothing')

  press(probe, InsertKey)
  assertEqual(probe.interface.isVisible(), true, 'Insert opens the probe')
  assertEqual(created, 2, 'root and nested element built')
  assertEqual(modes[1][1], 'set', 'interface mode set')
  assertEqual(modes[1][2], 'Interface', 'interface mode name')
  assertEqual(#modes[1][3].windows, 0, 'no vanilla windows')
  assertEqual(logged 'opened: screen 1920x1080', 1, 'conditions logged')

  local rootLayout = findRoot(layouts)
  assert(rootLayout, 'root is on the Windows layer')

  local names = { 'Image', 'Text', 'Flex', 'Element' }
  local types = { 'Image', 'Text', 'Flex', 'Widget' }
  for index = 1, #names do
    local name = names[index]
    local frame = viewport(rootLayout, name)
    assertEqual(frame.type, 'Widget', StrFormat('%s: viewport is a Widget', name))
    assertEqual(frame.props.size.x, 120, StrFormat('%s: viewport width', name))
    assertEqual(frame.props.size.y, 120, StrFormat('%s: viewport height', name))

    local child = overflowing(rootLayout, name)
    assertEqual(child.type, types[index], StrFormat('%s: child type', name))
    assertEqual(child.props.position.x, -40, StrFormat('%s: child x', name))
    assertEqual(child.props.position.y, -40, StrFormat('%s: child y', name))
    assertEqual(child.props.size.x, 200, StrFormat('%s: child width', name))
    assertEqual(child.props.size.y, 200, StrFormat('%s: child height', name))
  end
  assert(viewport(rootLayout, 'Element').content[2].layout, 'Element case holds a nested Element')

  frames(probe, 9)
  assertEqual(screenshots, 0, 'no screenshot before the window has settled')
  frames(probe, 5)
  assertEqual(screenshots, 1, 'one screenshot')
  assertEqual(logged 'screenshot requested', 1, 'screenshot logged')

  local image = overflowing(rootLayout, 'Image')
  move(image, 50, 50)
  move(image, 60, 60)
  assertEqual(
    logged 'Image: pointer event inside the frame at (10, 10)',
    1,
    'inside hit logged once'
  )
  assertEqual(#messages, 0, 'inside hits show no message')

  move(image, 10, 10)
  move(image, 199, 199)
  assertEqual(
    logged 'Image: pointer event OUTSIDE the frame at (-30, -30)',
    1,
    'outside hit logged'
  )
  assertEqual(logged 'Image: pointer event OUTSIDE', 1, 'outside hit logged once')
  assertEqual(#messages, 1, 'outside hit shown once')

  move(image, 159, 50)
  assertEqual(logged 'Image: pointer event inside', 1, 'right edge is inside')
  move(image, 160, 50)

  local flexRows = overflowing(rootLayout, 'Flex').content
  assertEqual(#flexRows, 5, 'flex rows')
  move(flexRows[2], 60, 10)
  assertEqual(logged 'Flex: pointer event inside the frame at (20, 10)', 1, 'flex row inside')
  move(flexRows[5], 60, 10)
  assertEqual(logged 'Flex: pointer event OUTSIDE the frame at (20, 130)', 1, 'flex row outside')

  local nested = overflowing(rootLayout, 'Element').content[1]
  move(nested, 0, 0)
  assertEqual(logged 'Element: pointer event OUTSIDE the frame at (-40, -40)', 1, 'element outside')

  press(probe, InsertKey)
  assertEqual(probe.interface.isVisible(), false, 'Insert closes the probe')
  assertEqual(destroyed, 2, 'root and nested element destroyed')
  assertEqual(modes[2][1], 'remove', 'interface mode removed')
  assertEqual(logged 'summary Image: pointer events inside=3 outside=3', 1, 'image summary')
  assertEqual(logged 'summary Text: pointer events inside=0 outside=0', 1, 'text summary')
  assertEqual(logged 'summary Flex: pointer events inside=1 outside=1', 1, 'flex summary')
  assertEqual(logged 'summary Element: pointer events inside=0 outside=1', 1, 'element summary')

  press(probe, InsertKey)
  assertEqual(created, 4, 'opens again')
  probe.eventHandlers.UiModeChanged { oldMode = 'Interface', newMode = nil }
  assertEqual(probe.interface.isVisible(), false, 'leaving interface mode closes the probe')
  assertEqual(destroyed, 4, 'closed probe is destroyed')
  assertEqual(#modes, 3, 'mode is not removed twice')
  assertEqual(logged 'summary Image: pointer events inside=0 outside=0', 1, 'counts start over')

  frames(probe, 20)
  assertEqual(screenshots, 1, 'no screenshot after closing')

  uiMock.create = create
end

local function testWithoutScreenshots()
  canTakeScreenshot = false
  local shown = #messages
  local probe = loadProbe()

  press(probe, InsertKey)
  frames(probe, 10)
  assertEqual(screenshots, 1, 'no Lua screenshot on a build without one')
  assertEqual(#messages, shown + 1, 'asks for a screenshot by hand')
  assertEqual(logged 'cannot take a screenshot from Lua', 1, 'limit logged')
  press(probe, InsertKey)
end

testProbe()
testWithoutScreenshots()

print = RealPrint
print 'H3UI crop probe tests passed'
