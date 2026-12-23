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

package.preload['openmw.ui'] = function() return { ALIGNMENT = { Center = 'Center' } } end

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
  local tokens =
    { ['textSize.normal'] = 16, ['textSize.header'] = 18, ['color.disabled'] = 'disabled' }
  -- `replaced` counts how often the rows were drawn again.
  local ctx = { replaced = 0, theme = { token = function(path) return tokens[path] end } }

  local function component(kind)
    return function(spec)
      local layout = { component = kind }
      for key, value in next, spec or {} do
        layout[key] = value
      end
      layout.content = layout.children
      return layout
    end
  end

  for _, kind in next, { 'text', 'row', 'column', 'scroll', 'button', 'box', 'divider' } do
    ctx[kind] = component(kind)
  end
  ctx.component = function(kind, spec) return component(kind)(spec) end
  ctx.token = function(path) return path end
  ctx.settings = function(spec) return settingsRecipe(ctx, spec) end
  ctx.setChildren = function(layout, children)
    if layout.component == 'scroll' then ctx.replaced = ctx.replaced + 1 end
    layout.children, layout.content = children, children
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
  -- The section itself stays: the page module subscribes to it once, as it would in the engine.
  writes, pending = {}, {}
  local section = storageSection 'SettingsTest'
  for key in next, section.values do
    section.values[key] = nil
  end
  for key, value in next, values or {} do
    section.values[key] = value
  end
  return section
end

-- The rows of a page, which stand in the part of it that scrolls.
---@param page table
---@return table[]
local function rowsOf(page) return page.children[1].children end

-- What the bottom of the page says.
---@param page table
---@return string
local function explained(page) return page.children[3].children[1].text end

-- The row a field was drawn as, and the control in it, out of its frame and from between its
-- buttons: the label comes first.
---@param page table
---@param key string
---@return table control
---@return table row
---@return table field The whole field layout, as the page holds it.
local function controlOf(page, key)
  for index = 1, #rowsOf(page) do
    local child = rowsOf(page)[index]
    if child.name == StrFormat('field_SettingsTest_%s', key) then
      local row = child.children[1]
      local control = row.children[2]
      if control.component == 'row' then control = control.children[2] end
      if control.component == 'box' then control = control.children[1] end
      return control, row, child
    end
  end
  error(StrFormat('no field %s on the page', key), 2)
end

local function testAPageShowsWhatIsStored()
  fresh { on = true, low = 10, high = 30, volume = 0.25, mode = 'loud', label = 'hello' }
  local ctx = newContext()
  local page = settingsPage(ctx, { groups = { group() }, name = 'page' })

  assertEqual(page.children[1].component, 'scroll', 'the rows scroll')
  assertEqual(page.name, 'page', 'under the name given')
  assertEqual(page.props.size.x, 900, 'at the default width')
  assertEqual(#rowsOf(page), 7, 'a heading and six fields')

  local heading = rowsOf(page)[1]
  assertEqual(
    heading.children[1].children[1].text,
    'Test:group',
    'the group is named in its own context'
  )
  assertEqual(heading.props.position.y, 0, 'the heading comes first')
  assertEqual(heading.props.position.x, 12, 'clear of the edge')
  assertEqual(heading.props.size.x, 760, 'and no wider than reads well')

  local toggle, row, field = controlOf(page, 'on')
  assertEqual(toggle.component, 'toggle', 'a toggle')
  assertEqual(toggle.value, true, 'with its stored value')
  assertEqual(toggle.onLabel, 'Interface:Yes', 'worded as the engine words it')
  assertEqual(row.children[1].text, 'Test:on_name', 'the field is named')
  assertEqual(#field.children, 1, 'on a line of its own')
  assertEqual(row.children[1].external.grow, 1, 'the name takes the room the control leaves')
  assertEqual(field.props.position.y, 36, 'a field follows the heading')

  local low, lowRow, lowField = controlOf(page, 'low')
  assertEqual(low.component, 'numberInput', 'a number')
  assertEqual(low.value, 10, 'with its stored value')
  assertEqual(low.max, 29, 'limited by the field it follows')
  assertEqual(low.integer, true, 'whole')
  assertEqual(lowRow.children[1].text, 'Test:low_name', 'and named')
  assertEqual(lowField.props.position.y, 70, 'under the field before it')
  assertEqual(lowField.props.size.y, 34, 'and one line tall')

  assertEqual(controlOf(page, 'high').min, 11, 'a lower limit follows too')
  assertEqual(controlOf(page, 'volume').component, 'slider', 'a slider')
  assertEqual(controlOf(page, 'volume').value, 0.25, 'with its stored value')

  local mode = controlOf(page, 'mode')
  assertEqual(mode.selected, 2, 'the stored option is selected')
  assertEqual(mode.items[2], 'Test:loud', 'options are named in the group\'s context')
  assertEqual(controlOf(page, 'label').text, 'hello', 'text as stored')

  assertEqual(page.children[1].contentSize, 36 + 34 * 6, 'the content is as long as its rows')
  assertEqual(#writes, 0, 'showing a page writes nothing')
end

local function testThePageExplainsWhatIsPointedAtOrHasFocus()
  fresh { on = true }
  local written = group()
  written.fields[2].description = 'low_about'
  local follow
  local page = settingsPage(newContext(), {
    groups = { written },
    followFocus = function(given) follow = given end,
  })
  assertEqual(explained(page), 'Test:group_about', 'the group is explained until then')

  local _, onRow, on = controlOf(page, 'on')
  on.events.focusGain()
  assertEqual(explained(page), 'Test:on_about', 'the row under the pointer')
  on.events.focusLoss()
  assertEqual(explained(page), 'Test:group_about', 'for as long as it is there')

  local _, lowRow, low = controlOf(page, 'low')
  on.events.focusGain()
  follow(lowRow.children[2].children[3])
  assertEqual(explained(page), 'Test:low_about', 'focus moving takes over from a resting pointer')
  on.events.focusLoss()
  assertEqual(explained(page), 'Test:low_about', 'and stays when the pointer leaves')
  follow(onRow.children[2])
  assertEqual(explained(page), 'Test:on_about', 'following from control to control')
  low.events.focusGain()
  assertEqual(explained(page), 'Test:low_about', 'until the pointer moves again')
  low.events.focusLoss()
  follow(nil)
  assertEqual(explained(page), 'Test:group_about', 'or nothing has focus')

  local _, _, label = controlOf(page, 'label')
  label.events.focusGain()
  assertEqual(explained(page), 'Test:group_about', 'a field that says nothing has its group\'s')
end

local function testThePageHasRoomForItsLongestExplanation()
  fresh()
  local written = group()
  -- Two lines as written, the second too long for one line of a page this wide.
  written.fields[1].description = 'short\n' .. string.rep('long ', 55)
  local page = settingsPage(newContext(), { groups = { written } })

  -- 280 letters at 8.4 pixels each across 876 pixels are three lines, after the short one.
  assertEqual(page.children[3].props.size.y, 4 * 18, 'the bottom is as tall as its longest text')
  assertEqual(page.children[1].props.size.y, 640 - 4 * 18 - 12, 'and the rows have the rest')

  local plain = group()
  plain.description, plain.fields[1].description = nil, nil
  page = settingsPage(newContext(), { groups = { plain } })
  assertEqual(#page.children, 1, 'a page with nothing to explain is all rows')
  assertEqual(page.children[1].props.size.y, 640, 'to the bottom')
end

local function testALongNameWrapsBesideItsControl()
  fresh()
  local written = group()
  -- 80 letters at 8.4 pixels are 672 pixels, and a toggle leaves 476 - 60 - 106 = 310.
  written.fields[1].name = string.rep('n', 80)
  local page = settingsPage(
    newContext(),
    { groups = { written }, size = require('openmw.util').vector2(518, 400) }
  )

  local _, row, field = controlOf(page, 'on')
  local label = row.children[1]
  assertEqual(label.props.size.x, 310, 'a name has the room its control leaves')
  assertEqual(label.props.wordWrap, true, 'and wraps in it')
  assertEqual(label.props.size.y, 3 * 18, 'over the lines it needs')
  local _, _, nextField = controlOf(page, 'low')
  assertEqual(
    nextField.props.position.y - field.props.position.y,
    34 + 2 * 18,
    'and the field is taller by the lines past the first'
  )

  local _, shortRow = controlOf(page, 'low')
  assertEqual(shortRow.children[1].props.size.y, 18, 'a short name has one line')
  assertEqual(shortRow.children[1].props.size.x, 476 - 158 - 106, 'beside a number')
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
  assertEqual(low.tone, 'muted', 'in the look of a disabled field')
  local _, lowRow = controlOf(page, 'low')
  assertEqual(lowRow.children[1].props.textColor, 'disabled', 'its name too')
  local _, onRow = controlOf(page, 'on')
  assertEqual(onRow.children[1].props.textColor, nil, 'but not that of one that can be changed')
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
  assertEqual(#rowsOf(page), 7, 'a group checked already is taken as it is')
end

local function testAChangeMadeElsewhereRedrawsOneRow()
  local section =
    fresh { on = true, low = 10, high = 30, volume = 0.25, mode = 'loud', label = 'hi' }
  local ctx = newContext()
  local page = settingsPage(ctx, { groups = { group() } })
  local before = {}
  for index = 1, #rowsOf(page) do
    before[index] = rowsOf(page)[index]
  end

  section:set('volume', 0.75)
  settle()

  assertEqual(ctx.replaced, 1, 'the page is redrawn once')
  assertEqual(controlOf(page, 'volume').value, 0.75, 'with the new value')
  local changed = 0
  for index = 1, #rowsOf(page) do
    if rowsOf(page)[index] ~= before[index] then changed = changed + 1 end
  end
  assertEqual(changed, 1, 'and only the row of the field that changed is new')
  assertEqual(#writes, 1, 'the page writes nothing back')
end

local function testAPagesOwnWriteRedrawsNothing()
  fresh { on = true, low = 10, high = 30, volume = 0.25, mode = 'loud', label = 'hi' }
  local ctx = newContext()
  local page = settingsPage(ctx, { groups = { group() } })

  controlOf(page, 'volume').onChange(0.75)
  controlOf(page, 'label').onCommit 'there'
  settle()

  assertEqual(ctx.replaced, 0, 'the control that wrote the value shows it already')
  assertEqual(#writes, 2, 'and the notice of a write is not answered with another')
end

local function testANoticeThatBringsNothingNewRedrawsNothing()
  local section = fresh { on = true, low = 10, high = 30, volume = 0.25 }
  local ctx = newContext()
  settingsPage(ctx, { groups = { group() } })

  section:set('volume', 0.75)
  settle()
  section.subscribers[1]('SettingsTest', 'volume')
  section.subscribers[1]('SettingsTest', 'not_a_field')

  assertEqual(ctx.replaced, 1, 'the same value heard twice is drawn once')
end

local function testAFieldFollowsTheFieldsItLeansOn()
  local section = fresh { on = true, low = 10, high = 30 }
  local ctx = newContext()
  local page = settingsPage(ctx, { groups = { group() } })

  controlOf(page, 'on').onChange(false)
  settle()
  assertEqual(ctx.replaced, 1, 'switching a toggle redraws the page once')
  assertEqual(
    controlOf(page, 'low').component,
    'text',
    'what it switches off can no longer be changed'
  )
  assertEqual(controlOf(page, 'high').component, 'text', 'every field of it')
  assertEqual(controlOf(page, 'on').component, 'toggle', 'the toggle is not redrawn')

  controlOf(page, 'on').onChange(true)
  settle()
  assertEqual(controlOf(page, 'low').component, 'numberInput', 'and can be again once it is on')

  controlOf(page, 'high').onCommit(20)
  settle()
  assertEqual(controlOf(page, 'low').max, 19, 'a limit follows the field it is taken from')

  section:set('high', 5)
  settle()
  assertEqual(
    controlOf(page, 'low').value,
    4,
    'a value its new limit leaves outside is shown inside it'
  )
  assertEqual(section.values.low, 10, 'but is not written over')
end

local function testAWholeSectionChangeRedrawsEveryFieldThatDiffers()
  local section =
    fresh { on = true, low = 10, high = 30, volume = 0.25, mode = 'loud', label = 'hi' }
  local ctx = newContext()
  local page = settingsPage(ctx, { groups = { group() } })

  section:reset { on = true, low = 10, high = 30, volume = 1, mode = 'calm', label = 'hi' }
  settle()

  assertEqual(ctx.replaced, 1, 'one redraw for the whole section')
  assertEqual(controlOf(page, 'volume').value, 1, 'with every new value')
  assertEqual(controlOf(page, 'mode').selected, 1, 'of every kind')
end

local function testTwoPagesFollowOneSection()
  local section = fresh { on = true, volume = 0.25 }
  local first, second = newContext(), newContext()
  local one = settingsPage(first, { groups = { group() } })
  local two = settingsPage(second, { groups = { group() } })

  assertEqual(#section.subscribers, 1, 'a section is subscribed to once')

  controlOf(one, 'volume').onChange(0.5)
  settle()
  assertEqual(first.replaced, 0, 'the page that wrote is not redrawn')
  assertEqual(second.replaced, 1, 'the other page is')
  assertEqual(controlOf(two, 'volume').value, 0.5, 'with the value the first wrote')
end

local function testAPageNoLongerShownIsLetGo()
  -- Luau only reports memory; the collection this test needs is asked for where it can be.
  if not pcall(collectgarbage, 'collect') then return end

  local section = fresh { on = true, volume = 0.25 }
  local held = setmetatable({}, { __mode = 'v' })
  do
    local ctx = newContext()
    held.page = settingsPage(ctx, { groups = { group() } })
    held.ctx = ctx
  end

  -- A compiled trace holds the tables it was specialised on; see the focus suite.
  if jit then jit.flush() end
  collectgarbage 'collect'
  collectgarbage 'collect'
  assertEqual(held.page, nil, 'the subscription does not keep a page alive')

  section:set('volume', 0.75)
  settle()
  assertEqual(held.ctx, nil, 'and a change after that reaches nothing')
end

-- The button that puts a field back, which follows the field's control.
---@param page table
---@param key string
---@return table?
local function resetOf(page, key)
  local _, row = controlOf(page, key)
  return row.children[3].children[1]
end

local function testANumberIsSteppedByItsButtons()
  local section = fresh { on = true, low = 28, high = 30 }
  local written = group()
  written.fields[#written.fields + 1] =
    { key = 'ratio', kind = 'numberInput', name = 'r', default = 0.1, min = 0, max = 1, step = 0.1 }
  written.fields[#written.fields + 1] =
    { key = 'part', kind = 'numberInput', name = 'p', default = 1, min = 0, max = 2 }
  local page = settingsPage(newContext(), { groups = { written } })

  ---@param key string
  ---@param name 'less'|'more'
  local function press(key, name)
    local _, row = controlOf(page, key)
    local button = row.children[2].children[name == 'less' and 1 or 3]
    assertEqual(button.name, name, 'the buttons stand on either side of the number')
    assertEqual(button.onActivate(), true, 'and use the press')
    settle()
  end

  press('low', 'more')
  assertEqual(section.values.low, 29, 'a whole number goes up by one')
  assertEqual(controlOf(page, 'low').value, 29, 'and the page shows it')
  press('low', 'more')
  assertEqual(section.values.low, 29, 'as far as its limit')
  press('low', 'less')
  assertEqual(section.values.low, 28, 'and down')

  press('ratio', 'more')
  press('ratio', 'more')
  assertEqual(section.values.ratio, 0.3, 'a step adds no digits of its own')
  press('part', 'less')
  assertEqual(section.values.part, 0.9, 'without a step it is a twentieth of the range')
  assertEqual(controlOf(page, 'part').focusable, false, 'focus goes to the buttons')
end

local function testAFieldIsPutBackToItsDefault()
  local section =
    fresh { on = true, low = 10, high = 30, volume = 0.25, mode = 'loud', label = 'hi' }
  local ctx = newContext()
  local page = settingsPage(ctx, { groups = { group() } })

  local button = resetOf(page, 'volume')
  assertEqual(button.component, 'button', 'a field that was changed has a button')
  assertEqual(button.label, 'H3:settings_reset_field', 'named by H3UI')

  assertEqual(button.onActivate(), true, 'the press is used')
  settle()
  assertEqual(section.values.volume, 0.5, 'the default is written')
  assertEqual(controlOf(page, 'volume').value, 0.5, 'and the control is drawn with it')
  assertEqual(ctx.replaced, 1, 'in one redraw')
  assertEqual(#writes, 1, 'of one write')

  assertEqual(resetOf(page, 'volume'), nil, 'a field at its default has nothing to put back')
  controlOf(page, 'volume').onChange(0.75)
  assertEqual(resetOf(page, 'volume').component, 'button', 'and has the button once it is changed')
  controlOf(page, 'volume').onChange(0.5)
  assertEqual(resetOf(page, 'volume'), nil, 'and not once it is changed back')
  assertEqual(section.values.low, 10, 'and no other field is touched')
end

local function testAGroupIsPutBackToItsDefaults()
  local section =
    fresh { on = true, low = 10, high = 30, volume = 0.5, mode = 'loud', label = 'hi' }
  local ctx = newContext()
  local page = settingsPage(ctx, { groups = { group() } })

  local button = rowsOf(page)[1].children[1].children[2]
  assertEqual(button.label, 'H3:settings_reset_group', 'the heading has a button for the group')
  button.onActivate()
  settle()

  assertEqual(section.values.low, 0, 'every field is written')
  assertEqual(section.values.high, 120, 'with its default')
  assertEqual(section.values.mode, 'calm', 'of every kind')
  assertEqual(section.values.label, 'x', 'text too')
  assertEqual(#writes, 4, 'but not one that held its default already')
  assertEqual(controlOf(page, 'low').value, 0, 'and the page shows them')
  assertEqual(controlOf(page, 'mode').selected, 1, 'each one')
end

local function testAFieldThatCannotBeChangedCannotBePutBack()
  fresh { on = false, low = 10, high = 30 }
  local page = settingsPage(newContext(), { groups = { group() } })

  assertEqual(resetOf(page, 'low'), nil, 'a field its toggle switches off has no button')
  assertEqual(resetOf(page, 'on').component, 'button', 'the toggle has one')
end

-- A group whose colour draws its own control, stored in capitals to tell stored from shown.
local function paint(overrides)
  local built = {}
  local colour = {
    key = 'colour',
    kind = 'custom',
    name = 'colour_name',
    default = 'RED',
    renderer = 'Paint',
    width = 200,
    height = 60,
    get = function(stored) return stored:lower() end,
    set = function(value, store) store(value:upper()) end,
    build = function(control)
      built[#built + 1] = control
      return { component = 'paint', value = control.value }
    end,
  }
  for key, value in next, overrides or {} do
    colour[key] = value
  end

  return {
    key = 'SettingsTest',
    l10n = 'Test',
    name = 'group',
    fields = {
      { kind = 'header', name = 'looks', description = 'looks_about' },
      { key = 'on', kind = 'toggle', name = 'on_name', default = true },
      colour,
      { key = 'again', kind = 'engine', name = 'again', default = false, renderer = 'Reset' },
    },
  },
    built
end

local function testAHeaderStandsAboveTheFieldsAfterIt()
  fresh { on = true, colour = 'RED' }
  local page = settingsPage(newContext(), { groups = { (paint()) } })

  assertEqual(#rowsOf(page), 4, 'a heading, a header and two fields; one is for the engine page')
  local header = rowsOf(page)[2]
  assertEqual(header.children[1].children[1].text, 'Test:looks', 'the header is named')
  local _, _, field = controlOf(page, 'colour')
  field.events.focusGain()
  assertEqual(explained(page), 'Test:looks_about', 'and speaks for a field that says nothing')
  assertEqual(header.props.position.y, 36, 'under the heading')
  assertEqual(rowsOf(page)[3].props.position.y, 72, 'and above its fields')
end

local function testACustomFieldDrawsItsOwnControl()
  local section = fresh { on = true, colour = 'BLUE' }
  local ctx = newContext()
  local options, built = paint()
  local page = settingsPage(ctx, { groups = { options } })

  local control, _, field = controlOf(page, 'colour')
  assertEqual(control.component, 'paint', 'the layout it built')
  assertEqual(control.value, 'blue', 'from the value as it reads it')
  assertEqual(field.props.size.y, 70, 'with the height it asked for')
  assertEqual(built[1].enabled, true, 'told whether it can be changed')

  built[1].set 'green'
  assertEqual(section.values.colour, 'GREEN', 'its value is written its own way')
  settle()
  assertEqual(controlOf(page, 'colour').value, 'green', 'and shown')

  local before = ctx.replaced
  built[#built].redraw()
  assertEqual(ctx.replaced, before + 1, 'it can be drawn again without a change')

  resetOf(page, 'colour').onActivate()
  assertEqual(section.values.colour, 'RED', 'its default is written its own way too')
end

local function testACustomFieldFollowsOthers()
  local section = fresh { on = true, colour = 'BLUE' }
  local options, built = paint { enabledBy = 'on' }
  local page = settingsPage(newContext(), { groups = { options } })

  section:set('on', false)
  settle()
  assertEqual(built[#built].enabled, false, 'a field switched off still draws itself')
  assertEqual(resetOf(page, 'colour'), nil, 'and cannot be put back')
end

local function testAGroupMayPutItselfBack()
  fresh { on = false, colour = 'BLUE' }
  local options = paint()
  local times = 0
  options.reset = function() times = times + 1 end
  local page = settingsPage(newContext(), { groups = { options } })

  rowsOf(page)[1].children[1].children[2].onActivate()
  assertEqual(times, 1, 'its own reset runs')
  assertEqual(#writes, 0, 'in place of writing each default')
end

testAHeaderStandsAboveTheFieldsAfterIt()
testACustomFieldDrawsItsOwnControl()
testACustomFieldFollowsOthers()
testAGroupMayPutItselfBack()
testAPageShowsWhatIsStored()
testThePageExplainsWhatIsPointedAtOrHasFocus()
testThePageHasRoomForItsLongestExplanation()
testANumberIsSteppedByItsButtons()
testALongNameWrapsBesideItsControl()
testAChangeIsWrittenAtOnce()
testAnEqualValueIsNotWritten()
testAValueIsWrittenWithinItsLimits()
testAnInvalidStoredValueIsShownValidAndLeftAlone()
testAFieldItsToggleSwitchesOffShowsItsValue()
testGroupsAreChecked()
testAChangeMadeElsewhereRedrawsOneRow()
testAPagesOwnWriteRedrawsNothing()
testANoticeThatBringsNothingNewRedrawsNothing()
testAFieldFollowsTheFieldsItLeansOn()
testAWholeSectionChangeRedrawsEveryFieldThatDiffers()
testTwoPagesFollowOneSection()
testAPageNoLongerShownIsLetGo()
testAFieldIsPutBackToItsDefault()
testAGroupIsPutBackToItsDefaults()
testAFieldThatCannotBeChangedCannotBePutBack()

print 'H3UI settings page tests passed'
