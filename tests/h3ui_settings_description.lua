---@omw-context none

local StrFind, StrFormat = string.find, string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_settings_description%.lua$' or '.'

package.path = StrFormat('%s/content/h3lp_yours3lf/?.lua;%s', root, package.path)

local description = require 'scripts.h3.settingsPage.description'

local describe, enabled, limits, valid =
  description.describe, description.enabled, description.limits, description.valid

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual)), 2)
  end
end

---@param fields table[]
---@return table
local function group(fields)
  return { key = 'SettingsTest', l10n = 'Test', name = 'group', fields = fields }
end

---@param overrides table
---@return table
local function field(overrides)
  local result = { key = 'a', kind = 'toggle', name = 'a_name', default = false }
  for key, value in next, overrides do
    result[key] = value
  end
  return result
end

---@param options any
---@param fragment string
---@param message string
local function assertRefused(options, fragment, message)
  local ok, problem = pcall(describe, options)
  assertEqual(ok, false, message)
  if not StrFind(problem, fragment, 1, true) then
    error(StrFormat('%s: the message does not say %q: %s', message, fragment, problem), 2)
  end
end

local function testAGroupIsCheckedAndCopied()
  local written = group {
    field {},
    field { key = 'n', kind = 'numberInput', default = 3, min = 0, max = 10, integer = true },
    field { key = 's', kind = 'slider', default = 0.5, min = 0, max = 1, step = 0.1 },
    field { key = 'c', kind = 'selector', default = 'two', options = { 'one', 'two' } },
    field { key = 't', kind = 'textInput', default = '' },
  }
  local described = describe(written)

  assertEqual(described.key, 'SettingsTest', 'the section')
  assertEqual(described.scope, 'player', 'the scope defaults to player')
  assertEqual(described.permanentStorage, true, 'values outlive a save unless told otherwise')
  assertEqual(#described.fields, 5, 'every field')
  assertEqual(described.fields[2].key, 'n', 'in the order written')
  assertEqual(described.byKey.s.step, 0.1, 'found by key')
  assertEqual(described.byKey.t.min, nil, 'a text field has no limits')
  assertEqual(description.isDescribed(described), true, 'a checked group is known')
  assertEqual(description.isDescribed(written), false, 'from the table it was made from')

  written.fields[4].options[1] = 'changed'
  assertEqual(described.byKey.c.options[1], 'one', 'a later change to the source does not reach it')

  local kept = describe {
    key = 'SettingsTest',
    l10n = 'Test',
    name = 'group',
    permanentStorage = false,
    fields = { field {} },
  }
  assertEqual(kept.permanentStorage, false, 'a group may be stored with the save')
end

local function testAnOpenNumberHasNoLimits()
  local described = describe(group { field { kind = 'numberInput', default = 5 } })
  local number = described.fields[1]

  assertEqual(number.min, -math.huge, 'no lower limit')
  assertEqual(number.max, math.huge, 'no upper limit')
  assertEqual(number.integer, false, 'fractions unless told otherwise')
end

local function testMistakesNameTheField()
  assertRefused(nil, 'must be a table', 'no description')
  assertRefused({ l10n = 'Test', name = 'g', fields = {} }, 'no section key', 'no section')
  assertRefused(
    { key = 'SettingsTest', name = 'g', fields = { field {} } },
    'SettingsTest: no localisation context',
    'no context'
  )
  assertRefused(
    { key = 'SettingsTest', l10n = 'Test', fields = { field {} } },
    'no name',
    'no group name'
  )
  assertRefused(group {}, 'no fields', 'an empty group')
  assertRefused(
    { key = 'SettingsTest', scope = 'global', l10n = 'Test', name = 'g', fields = { field {} } },
    'global sections are not supported yet',
    'a global section'
  )
  assertRefused(
    { key = 'SettingsTest', scope = 'save', l10n = 'Test', name = 'g', fields = { field {} } },
    'unknown storage scope: save',
    'an unknown scope'
  )

  assertRefused(group { { kind = 'toggle' } }, 'field 1 has no key', 'a field without a key')
  assertRefused(group { field {}, field {} }, 'field a is described twice', 'a key used twice')
  assertRefused(
    group { field { kind = 'dial' } },
    'field a has an unknown kind: dial',
    'an unknown kind'
  )
  assertRefused(
    group { { key = 'a', kind = 'toggle', default = true } },
    'field a has no name',
    'no name'
  )
  assertRefused(
    group { { key = 'a', kind = 'toggle', name = 'a_name' } },
    'field a has no default',
    'no default'
  )
  assertRefused(
    group { field { default = 1 } },
    'the default of a toggle must be a boolean',
    'a default of the wrong type'
  )
end

local function testNumberLimitsAreChecked()
  local function number(overrides)
    overrides.kind = overrides.kind or 'numberInput'
    return group { field(overrides) }
  end

  assertRefused(
    number { default = 11, min = 0, max = 10 },
    'the default 11 is outside 0 to 10',
    'above'
  )
  assertRefused(number { default = -1, min = 0 }, 'the default -1 is outside', 'below')
  assertRefused(number { default = 5, min = 9, max = 1 }, 'min is above max', 'crossed limits')
  assertRefused(
    number { default = 5, min = 'low' },
    'min must be a number',
    'a limit that is not a number'
  )
  assertRefused(number { default = 5, step = 0 }, 'step must be a number above zero', 'no step')
  assertRefused(
    number { default = 0.5, integer = true },
    'the default of a whole-number field must be whole',
    'a fraction in a whole-number field'
  )
  assertRefused(
    number { kind = 'slider', default = 1, min = 0 },
    'a slider needs min and max',
    'a slider with one end'
  )
end

local function testSelectorOptionsAreChecked()
  local function selector(overrides)
    overrides.kind = 'selector'
    return group { field(overrides) }
  end

  assertRefused(selector { default = 'x' }, 'a selector needs a list of options', 'no options')
  assertRefused(
    selector { default = 'x', options = {} },
    'a selector needs a list of options',
    'none'
  )
  assertRefused(
    selector { default = 'x', options = { 'y', 'z' } },
    'the default x is not among the options',
    'a default that is not offered'
  )
  assertRefused(
    selector { default = 'y', options = { 'y', 'y' } },
    'option y is listed twice',
    'an option twice'
  )
  assertRefused(
    selector { default = 'y', options = { 'y', 2 } },
    'option 2 is not a name',
    'a number'
  )
end

local function testDependenciesAreChecked()
  local toggle = field { key = 'on', default = true }
  local low = field { key = 'low', kind = 'numberInput', default = 0, min = 0, integer = true }

  assertRefused(
    group { toggle, field { enabledBy = 'missing' } },
    'field a: enabledBy must name another toggle of the group',
    'a toggle that does not exist'
  )
  assertRefused(
    group { low, field { enabledBy = 'low' } },
    'enabledBy must name another toggle',
    'a field that is not a toggle'
  )
  assertRefused(group { field { enabledBy = 'a' } }, 'enabledBy must name another toggle', 'itself')
  assertRefused(
    group { toggle, field { kind = 'numberInput', default = 1, minFrom = { key = 'on' } } },
    'minFrom names on, which is not a number field',
    'a limit from a toggle'
  )
  assertRefused(
    group { low, field { kind = 'numberInput', default = 1, maxFrom = 'low' } },
    'maxFrom must name a field as { key = ..., offset = ... }',
    'a limit that is not a table'
  )
  assertRefused(
    group { field { kind = 'numberInput', default = 1, minFrom = { key = 'a' } } },
    'minFrom names the field itself',
    'a limit from itself'
  )
  assertRefused(
    group {
      low,
      field { kind = 'numberInput', default = 1, minFrom = { key = 'low', offset = 'x' } },
    },
    'the offset of minFrom must be a number',
    'an offset that is not a number'
  )
  assertRefused(
    group { low, field { minFrom = { key = 'low' } } },
    'only a number field takes minFrom or maxFrom',
    'a limit on a toggle'
  )
end

local function silence()
  return describe(group {
    field { key = 'on', default = true },
    field {
      key = 'low',
      kind = 'numberInput',
      default = 0,
      min = 0,
      max = 119,
      integer = true,
      enabledBy = 'on',
      maxFrom = { key = 'high', offset = -1 },
    },
    field {
      key = 'high',
      kind = 'numberInput',
      default = 120,
      min = 0,
      integer = true,
      enabledBy = 'on',
      minFrom = { key = 'low', offset = 1 },
    },
  })
end

---@param values table
---@return fun(key: string): any
local function reader(values)
  return function(key) return values[key] end
end

local function testDependentsAreListed()
  local described = silence()

  assertEqual(table.concat(described.dependents.on, ','), 'low,high', 'what a toggle switches')
  assertEqual(table.concat(described.dependents.high, ','), 'low', 'what a limit moves')
  assertEqual(table.concat(described.dependents.low, ','), 'high', 'and the other way')
  assertEqual(described.byKey.high.minFrom.offset, 1, 'the offset is kept')
end

local function testLimitsFollowOtherFields()
  local described = silence()
  local low, high = described.byKey.low, described.byKey.high

  local min, max = limits(low, reader { high = 30 })
  assertEqual(min, 0, 'the lower limit is its own')
  assertEqual(max, 29, 'the upper limit follows the other field')

  min, max = limits(low, reader { high = 500 })
  assertEqual(max, 119, 'but never passes its own')

  min, max = limits(high, reader { low = 10 })
  assertEqual(min, 11, 'a lower limit follows too')
  assertEqual(max, math.huge, 'with no upper limit')

  min = limits(high, reader {})
  assertEqual(min, 0, 'a field with no value yet moves nothing')
end

local function testStoredValuesAreReadThroughTheLimits()
  local described = silence()
  local low, high = described.byKey.low, described.byKey.high
  local read = reader { low = 10, high = 30 }

  assertEqual(valid(low, 12, read), 12, 'a valid value is itself')
  assertEqual(valid(low, 40, read), 29, 'one above is the highest allowed')
  assertEqual(valid(low, -3, read), 0, 'one below is the lowest')
  assertEqual(valid(low, 12.6, read), 13, 'a fraction in a whole-number field is rounded')
  assertEqual(valid(low, 'many', read), 0, 'the wrong type is the default')
  assertEqual(valid(low, nil, read), 0, 'and so is nothing')
  assertEqual(valid(low, 0 / 0, read), 0, 'and not-a-number')
  assertEqual(valid(high, 5, read), 11, 'a followed limit applies')

  -- low may be at most high - 1 and at least 0: with high at 0 nothing fits, and the lower holds.
  assertEqual(valid(low, 7, reader { high = 0 }), 0, 'limits that cross leave the lower one')

  local others = describe(group {
    field { key = 'c', kind = 'selector', default = 'two', options = { 'one', 'two' } },
    field { key = 't', kind = 'textInput', default = 'x' },
    field {},
  })
  assertEqual(valid(others.byKey.c, 'one', read), 'one', 'an offered option is itself')
  assertEqual(valid(others.byKey.c, 'three', read), 'two', 'one no longer offered is the default')
  assertEqual(valid(others.byKey.t, 'anything', read), 'anything', 'text is itself')
  assertEqual(valid(others.byKey.t, 4, read), 'x', 'unless it is not text')
  assertEqual(valid(others.byKey.a, true, read), true, 'a toggle is itself')
end

local function testAFieldIsEnabledByItsToggle()
  local described = silence()

  assertEqual(enabled(described.byKey.on, reader {}), true, 'a field that leans on nothing')
  assertEqual(enabled(described.byKey.low, reader { on = true }), true, 'its toggle is on')
  assertEqual(enabled(described.byKey.low, reader { on = false }), false, 'its toggle is off')
  assertEqual(enabled(described.byKey.low, reader {}), false, 'its toggle has no value')
end

local function custom(overrides)
  local result = field {
    kind = 'custom',
    default = 'red',
    renderer = 'Paint',
    argument = { shades = 3 },
    width = 200,
    build = function() end,
  }
  for key, value in next, overrides or {} do
    result[key] = value
  end
  return result
end

local function testAFieldMayFollowAnyValue()
  local mode =
    field { key = 'mode', kind = 'selector', default = 'auto', options = { 'auto', 'own' } }
  local described = describe(group { mode, field { enabledBy = 'mode', enabledWhen = 'own' } })

  assertEqual(enabled(described.byKey.a, reader { mode = 'own' }), true, 'the value it waits for')
  assertEqual(enabled(described.byKey.a, reader { mode = 'auto' }), false, 'any other')
  assertEqual(described.dependents.mode[1], 'a', 'and it is drawn again when that changes')

  assertRefused(
    group { mode, field { enabledBy = 'mode', enabledWhen = 'loud' } },
    'field a: mode does not offer loud',
    'a value that can never be chosen'
  )
  assertRefused(
    group { mode, field { enabledBy = 'mode', enabledWhen = 1 } },
    'enabledWhen is not a value of mode',
    'a value of another type'
  )
  assertRefused(group { field { enabledWhen = true } }, 'enabledWhen needs enabledBy', 'no field')
end

local function testHeadersStoreNothing()
  local described = describe(group { { kind = 'header', name = 'colours' }, field {} })

  assertEqual(#described.fields, 2, 'a header has its place among the fields')
  local settings = description.engineGroup(described, 'Page').settings
  assertEqual(#settings, 1, 'and none among the engine settings')
  assertEqual(settings[1].key, 'a', 'which are the stored fields')

  assertRefused(group { { kind = 'header' } }, 'field 1: a header needs a name', 'no name')
  assertRefused(
    group { { kind = 'header', key = 'h', name = 'h' } },
    'a header stores nothing under a key',
    'a key'
  )
end

local function testCustomFieldsAreChecked()
  local described = describe(group {
    custom {
      get = function(stored) return stored ~= 'gone' and stored or nil end,
      dependsOn = { 'b' },
    },
    custom { key = 'b' },
    { key = 'keys', kind = 'custom', name = 'keys', width = 90, build = function() end },
    { key = 'again', kind = 'engine', name = 'again', default = false, renderer = 'Reset' },
  })

  assertEqual(described.dependents.b[1], 'a', 'a custom field is drawn again after those it names')
  assertEqual(valid(described.byKey.a, 'blue', reader {}), 'blue', 'it reads its own values')
  assertEqual(valid(described.byKey.a, 'gone', reader {}), 'red', 'the default for one it refuses')
  assertEqual(valid(described.byKey.a, nil, reader {}), 'red', 'and for none')

  local settings = description.engineGroup(described, 'Page').settings
  assertEqual(#settings, 3, 'the engine is told of every field that stores a value')
  assertEqual(settings[1].renderer, 'Paint', 'with the renderer named for it')
  assertEqual(settings[1].argument.shades, 3, 'and its argument')
  assertEqual(settings[3].key, 'again', 'one only its own page draws included')

  local function refused(overrides, fragment, message)
    assertRefused(group { custom(overrides) }, fragment, message)
  end
  refused({ width = 0 }, 'a custom field needs a width', 'no room')
  refused({ build = 'x' }, 'build must be a function', 'nothing to draw it')
  refused({ renderer = false }, 'a default needs a renderer', 'nothing for the engine to draw')
  refused({ dependsOn = { 'c' } }, 'dependsOn must name other fields', 'an unknown field')
  refused({ kind = 'toggle', default = true }, 'only a custom field takes', 'on another kind')
end

testAFieldMayFollowAnyValue()
testHeadersStoreNothing()
testCustomFieldsAreChecked()
testAGroupIsCheckedAndCopied()
testAnOpenNumberHasNoLimits()
testMistakesNameTheField()
testNumberLimitsAreChecked()
testSelectorOptionsAreChecked()
testDependenciesAreChecked()
testDependentsAreListed()
testLimitsFollowOtherFields()
testStoredValuesAreReadThroughTheLimits()
testAFieldIsEnabledByItsToggle()

print 'H3UI settings description tests passed'
