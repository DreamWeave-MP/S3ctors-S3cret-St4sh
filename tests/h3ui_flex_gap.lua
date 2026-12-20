---@omw-context none

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_flex_gap%.lua$' or '.'

package.path = root .. '/content/h3lp_yours3lf/?.lua;' .. package.path

local GetMetatable, NewProxy, PCall, StrFind, StrFormat, Type =
  getmetatable, newproxy, pcall, string.find, string.format, type

package.preload['openmw.ui'] = function()
  local function content(value)
    local proxy = NewProxy(true)
    local metatable = GetMetatable(proxy)
    metatable.__index = function(_, key)
      if key == 'add' then
        return function(_, child) value[#value + 1] = child end
      end
      if Type(key) == 'number' then return value[key] end
    end
    metatable.__len = function() return #value end
    return proxy
  end

  return {
    content = content,
    TYPE = { Flex = 'Flex', Widget = 'Widget' },
  }
end

local column = require 'scripts.h3.components.column'
local grid = require 'scripts.h3.components.grid'
local row = require 'scripts.h3.components.row'
local ui = require 'openmw.ui'

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual)), 2)
  end
end

local function assertFails(fn, fragment, message)
  local ok, failure = PCall(fn)
  assert(not ok, StrFormat('%s: did not fail', message))
  assert(StrFind(failure, fragment, 1, true), StrFormat('%s: failed with %s', message, failure))
end

local function child(name) return { type = 'Widget', name = name } end

local function assertChildren(layout, expected, message)
  local content = layout.content
  assertEqual(#content, #expected, StrFormat('%s: widget count', message))
  for index = 1, #expected do
    assertEqual(content[index], expected[index], StrFormat('%s: child %d', message, index))
  end
end

local function testLinear(name, build, horizontal)
  local first, second, third = child 'first', child 'second', child 'third'

  local spaced = build { gap = 6, first, second, third }
  assertChildren(spaced, { first, second, third }, StrFormat('%s with a gap', name))
  assertEqual(spaced.type, 'Flex', StrFormat('%s: type', name))
  assertEqual(spaced.props.gap, 6, StrFormat('%s: gap', name))
  assertEqual(spaced.props.horizontal, horizontal, StrFormat('%s: direction', name))

  local unspaced = build { first, second }
  assertChildren(unspaced, { first, second }, StrFormat('%s without a gap', name))
  assertEqual(unspaced.props.gap, nil, StrFormat('%s: no gap asked for', name))

  local zero = build { gap = 0, first, second }
  assertChildren(zero, { first, second }, StrFormat('%s with a zero gap', name))
  assertEqual(zero.props.gap, nil, StrFormat('%s: zero gap', name))

  local single = build { gap = 6, first }
  assertChildren(single, { first }, StrFormat('%s with one child', name))
  assertEqual(single.props.gap, 6, StrFormat('%s: one child keeps its gap', name))

  local empty = build { gap = 6 }
  assertEqual(empty.content, nil, StrFormat('%s: no children', name))

  local named = build { gap = 6, children = { first, second } }
  assertChildren(named, { first, second }, StrFormat('%s with named children', name))

  local explicit = ui.content { first, second, third }
  local passed = build { gap = 6, content = explicit }
  assertChildren(passed, { first, second, third }, StrFormat('%s with explicit content', name))

  local callerProps = { arrange = 'Center' }
  local copied = build { gap = 6, props = callerProps, first, second }
  assertEqual(copied.props.arrange, 'Center', StrFormat('%s: caller props kept', name))
  assertEqual(callerProps.gap, nil, StrFormat('%s: caller props not written', name))
  assertEqual(callerProps.horizontal, nil, StrFormat('%s: caller direction not written', name))

  local fromProps = build { props = { gap = 3 }, first, second }
  assertEqual(fromProps.props.gap, 3, StrFormat('%s: gap given as a prop', name))

  assertFails(
    function() build { gap = -1, first, second } end,
    'gap must be a non-negative number',
    StrFormat('%s with a negative gap', name)
  )
  assertFails(
    function() build { gap = '6', first, second } end,
    'gap must be a non-negative number',
    StrFormat('%s with a string gap', name)
  )
  assertFails(
    function() build { first, children = { second } } end,
    'not both',
    StrFormat('%s with two child lists', name)
  )
end

local function testGrid()
  local items = {}
  for index = 1, 5 do
    items[index] = child(StrFormat('item%d', index))
  end

  local spaced = grid { columns = 2, columnGap = 4, rowGap = 3, items = items }
  assertEqual(#spaced.content, 3, 'grid: one widget per row')
  assertEqual(spaced.props.gap, 3, 'grid: row gap')
  assertEqual(spaced.props.horizontal, false, 'grid: rows stack')

  local expected = { { items[1], items[2] }, { items[3], items[4] }, { items[5] } }
  for index = 1, #expected do
    local gridRow = spaced.content[index]
    assertChildren(gridRow, expected[index], StrFormat('grid row %d', index))
    assertEqual(gridRow.props.gap, 4, StrFormat('grid row %d: column gap', index))
    assertEqual(gridRow.props.horizontal, true, StrFormat('grid row %d: direction', index))
  end

  local rowProps = { arrange = 'Center' }
  local unspaced = grid { columns = 3, rowProps = rowProps, items = items }
  assertEqual(#unspaced.content, 2, 'grid without gaps: one widget per row')
  assertEqual(unspaced.props.gap, nil, 'grid without gaps: row gap')
  assertEqual(unspaced.content[1].props.gap, nil, 'grid without gaps: column gap')
  assertEqual(unspaced.content[1].props.arrange, 'Center', 'grid: row props kept')
  assertEqual(rowProps.horizontal, nil, 'grid: caller row props not written')

  local zero = grid { columns = 2, columnGap = 0, rowGap = 0, items = items }
  assertEqual(zero.props.gap, nil, 'grid with zero gaps: row gap')
  assertEqual(zero.content[1].props.gap, nil, 'grid with zero gaps: column gap')

  assertFails(
    function() grid { columns = 2, columnGap = -1, items = items } end,
    'columnGap must be a non-negative number',
    'grid with a negative column gap'
  )
  assertFails(
    function() grid { columns = 2, rowGap = -1, items = items } end,
    'rowGap must be a non-negative number',
    'grid with a negative row gap'
  )
end

testLinear('row', row, true)
testLinear('column', column, false)
testGrid()

print 'H3UI flex gap tests passed'
