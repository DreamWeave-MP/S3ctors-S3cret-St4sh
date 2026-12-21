---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_settings_page%.lua$' or '.'

package.path = StrFormat('%s/content/h3lp_yours3lf/?.lua;%s', root, package.path)

package.preload['openmw.async'] = function()
  return { callback = function(_, fn) return fn end }
end

package.preload['openmw.core'] = function()
  return {
    -- A name as its context and key, so a test can tell which context resolved it.
    l10n = function(context)
      return function(key) return StrFormat('%s:%s', context, key) end
    end,
  }
end

local sections = {}
local writes = {}

-- One section per name, as in the engine: every script that asks for it reads the same values,
-- and a subscriber hears of a change after the script that made it has returned.
local pending = {}
local function storageSection(name)
  if sections[name] then return sections[name] end

  local values, subscribers = {}, {}
  local section = {
    values = values,
    get = function(_, key) return values[key] end,
    set = function(_, key, value)
      writes[#writes + 1] = StrFormat('%s.%s=%s', name, key, tostring(value))
      values[key] = value
      for index = 1, #subscribers do
        pending[#pending + 1] = function() subscribers[index](name, key) end
      end
    end,
    reset = function(_, fresh)
      for key in next, values do
        values[key] = nil
      end
      for key, value in next, fresh or {} do
        values[key] = value
      end
      for index = 1, #subscribers do
        pending[#pending + 1] = function() subscribers[index](name, nil) end
      end
    end,
    subscribe = function(_, callback) subscribers[#subscribers + 1] = callback end,
    subscribers = subscribers,
  }
  sections[name] = section

  return section
end

-- Deliver what storage has to say, as the engine does between two script calls.
local function settle()
  while #pending > 0 do
    local batch = pending
    pending = {}
    for index = 1, #batch do
      batch[index]()
    end
  end
end

package.preload['openmw.storage'] = function() return { playerSection = storageSection } end

package.preload['openmw.util'] = function()
  return { vector2 = function(x, y) return { x = x, y = y } end }
end

local settingsPage = require 'scripts.h3.ui.recipes.settingsPage'
local settingsRecipe = require 'scripts.h3.ui.recipes.settings'

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual)), 2)
  end
end

-- A recipe context that records what it was asked to build. The settings recipe is the real one,
-- so a field reaches the test as the control the page would show.
local function newContext()
  local ctx = { replaced = 0 }

  local function component(kind)
    return function(spec)
      local layout = { component = kind }
      for key, value in next, spec or {} do
        layout[key] = value
      end
      return layout
    end
  end

  for _, kind in next, { 'text', 'row', 'column', 'scroll', 'button' } do
    ctx[kind] = component(kind)
  end
  ctx.component = function(kind, spec) return component(kind)(spec) end
  ctx.token = function(path) return path end
  ctx.settings = function(spec) return settingsRecipe(ctx, spec) end
  ctx.setChildren = function(layout, children)
    ctx.replaced = ctx.replaced + 1
    layout.children = children
  end

  return ctx
end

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
        maxFrom = { key = 'high', offset = -1 },
      },
      {
        key = 'high',
        kind = 'numberInput',
        name = 'high_name',
        default = 120,
        min = 0,
        integer = true,
        enabledBy = 'on',
        minFrom = { key = 'low', offset = 1 },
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

---@param values? table
---@return table section
local function fresh(values)
  sections, writes, pending = {}, {}, {}
  local section = storageSection 'SettingsTest'
  for key, value in next, values or {} do
    section.values[key] = value
  end
  return section
end

-- The row a field was drawn as, and the control in it: the label or label block comes first.
---@param page table
---@param key string
---@return table control
---@return table row
---@return table field The whole field layout, as the page holds it.
local function controlOf(page, key)
  for index = 1, #page.children do
    local child = page.children[index]
    if child.name == StrFormat('field_SettingsTest_%s', key) then
      local row = child.children[1]
      return row.children[2], row, child
    end
  end
  error(StrFormat('no field %s on the page', key), 2)
end

local function testAPageShowsWhatIsStored()
  fresh { on = true, low = 10, high = 30, volume = 0.25, mode = 'loud', label = 'hello' }
  local ctx = newContext()
  local page = settingsPage(ctx, { groups = { group() }, name = 'page' })

  assertEqual(page.component, 'scroll', 'the page scrolls')
  assertEqual(page.name, 'page', 'under the name given')
  assertEqual(page.props.size.x, 900, 'at the default width')
  assertEqual(#page.children, 7, 'a heading and six fields')

  local heading = page.children[1]
  assertEqual(heading.children[1].text, 'Test:group', 'the group is named in its own context')
  assertEqual(heading.children[2].text, 'Test:group_about', 'and described')
  assertEqual(heading.props.position.y, 0, 'the heading comes first')
  assertEqual(heading.props.size.x, 882, 'beside the scroll bar')

  local toggle, row, field = controlOf(page, 'on')
  assertEqual(toggle.component, 'toggle', 'a toggle')
  assertEqual(toggle.value, true, 'with its stored value')
  assertEqual(toggle.onLabel, 'Interface:Yes', 'worded as the engine words it')
  assertEqual(row.children[1].children[1].text, 'Test:on_name', 'the field is named')
  assertEqual(row.children[1].children[2].text, 'Test:on_about', 'and described under the name')
  assertEqual(row.children[1].external.grow, 1, 'the name takes the room the control leaves')
  assertEqual(field.props.position.y, 52, 'a field follows the heading')

  local low, lowRow, lowField = controlOf(page, 'low')
  assertEqual(low.component, 'numberInput', 'a number')
  assertEqual(low.value, 10, 'with its stored value')
  assertEqual(low.max, 29, 'limited by the field it follows')
  assertEqual(low.integer, true, 'whole')
  assertEqual(lowRow.children[1].text, 'Test:low_name', 'a field with no description is one line')
  assertEqual(lowField.props.position.y, 104, 'after a described field')
  assertEqual(lowField.props.size.y, 34, 'and shorter than one')

  assertEqual(controlOf(page, 'high').min, 11, 'a lower limit follows too')
  assertEqual(controlOf(page, 'volume').component, 'slider', 'a slider')
  assertEqual(controlOf(page, 'volume').value, 0.25, 'with its stored value')

  local mode = controlOf(page, 'mode')
  assertEqual(mode.selected, 2, 'the stored option is selected')
  assertEqual(mode.items[2], 'Test:loud', 'options are named in the group\'s context')
  assertEqual(controlOf(page, 'label').text, 'hello', 'text as stored')

  assertEqual(page.contentSize, 52 + 52 + 34 * 5, 'the content is as long as its rows')
  assertEqual(#writes, 0, 'showing a page writes nothing')
end

local function testAChangeIsWrittenAtOnce()
  fresh { on = true, low = 10, high = 30, volume = 0.25, mode = 'loud', label = 'hello' }
  local page = settingsPage(newContext(), { groups = { group() } })

  controlOf(page, 'on').onChange(false)
  controlOf(page, 'volume').onChange(0.75)
  controlOf(page, 'low').onCommit(12)
  controlOf(page, 'mode').onSelect(1)
  controlOf(page, 'label').onCommit 'there'

  assertEqual(
    table.concat(writes, ' '),
    'SettingsTest.on=false SettingsTest.volume=0.75 SettingsTest.low=12 '
      .. 'SettingsTest.mode=calm SettingsTest.label=there',
    'each change is written as it is made'
  )
  assertEqual(controlOf(page, 'low').onChange, nil, 'a number is not written on every key')
  assertEqual(controlOf(page, 'label').onChange, nil, 'nor is text')
end

local function testAnEqualValueIsNotWritten()
  fresh { on = true, low = 10, high = 30, volume = 0.25, mode = 'loud', label = 'hello' }
  local page = settingsPage(newContext(), { groups = { group() } })

  controlOf(page, 'on').onChange(true)
  controlOf(page, 'volume').onChange(0.25)
  controlOf(page, 'low').onCommit(10)
  controlOf(page, 'mode').onSelect(2)
  controlOf(page, 'label').onCommit 'hello'

  assertEqual(#writes, 0, 'a value the section holds already is not written again')
end

local function testAValueIsWrittenWithinItsLimits()
  fresh { on = true, low = 10, high = 30 }
  local page = settingsPage(newContext(), { groups = { group() } })

  controlOf(page, 'low').onCommit(1000)
  assertEqual(writes[1], 'SettingsTest.low=29', 'a number above its limit is written as the limit')

  controlOf(page, 'high').onCommit(40.4)
  assertEqual(writes[2], 'SettingsTest.high=40', 'a fraction in a whole-number field is rounded')

  controlOf(page, 'high').onCommit(12)
  assertEqual(writes[3], 'SettingsTest.high=30', 'a number below its followed limit is the limit')
end

local function testAnInvalidStoredValueIsShownValidAndLeftAlone()
  local section = fresh { on = true, low = 500, mode = 'gone', label = 7, volume = 'full' }
  local page = settingsPage(newContext(), { groups = { group() } })

  assertEqual(controlOf(page, 'low').value, 119, 'a number outside its limits is shown inside them')
  assertEqual(controlOf(page, 'mode').selected, 1, 'an option no longer offered is the default')
  assertEqual(controlOf(page, 'label').text, 'x', 'the wrong type is the default')
  assertEqual(controlOf(page, 'volume').value, 0.5, 'for a number too')
  assertEqual(controlOf(page, 'high').value, 120, 'a field never stored shows its default')
  assertEqual(#writes, 0, 'and nothing is corrected in storage')
  assertEqual(section.values.low, 500, 'the stored value stays until the player changes it')
end

local function testAFieldItsToggleSwitchesOffShowsItsValue()
  fresh { on = false, low = 10, high = 30 }
  local page = settingsPage(newContext(), { groups = { group() } })

  local low = controlOf(page, 'low')
  assertEqual(low.component, 'text', 'a field that cannot be changed is text, so focus passes it')
  assertEqual(low.text, '10', 'showing its value')
  assertEqual(low.role, 'disabled', 'in the look of a disabled field')
  assertEqual(controlOf(page, 'on').component, 'toggle', 'the toggle itself can be changed')
  assertEqual(
    controlOf(page, 'volume').component,
    'slider',
    'and so can a field that leans on nothing'
  )
end

local function testGroupsAreChecked()
  fresh()
  local ctx = newContext()

  local ok, problem = pcall(settingsPage, ctx, {})
  assertEqual(ok, false, 'a page needs groups')
  assert(problem:find('requires a list of groups', 1, true), problem)

  ok, problem = pcall(settingsPage, ctx, { groups = { group(), group() } })
  assertEqual(ok, false, 'a group cannot be shown twice')
  assert(problem:find('group SettingsTest is listed twice', 1, true), problem)

  local broken = group()
  broken.fields[1].kind = 'dial'
  ok, problem = pcall(settingsPage, ctx, { groups = { broken } })
  assertEqual(ok, false, 'a group written wrongly is refused')
  assert(problem:find('field on has an unknown kind: dial', 1, true), problem)

  local described = require('scripts.h3.settingsPage.description').describe(group())
  local page = settingsPage(ctx, { groups = { described } })
  assertEqual(#page.children, 7, 'a group checked already is taken as it is')
end

testAPageShowsWhatIsStored()
testAChangeIsWrittenAtOnce()
testAnEqualValueIsNotWritten()
testAValueIsWrittenWithinItsLimits()
testAnInvalidStoredValueIsShownValidAndLeftAlone()
testAFieldItsToggleSwitchesOffShowsItsValue()
testGroupsAreChecked()

print 'H3UI settings page tests passed'
