---@omw-context none

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_scroll%.lua$' or '.'

package.path = root .. '/content/h3lp_yours3lf/?.lua;' .. package.path

local GetMetatable, MathFloor, NewProxy, PCall, StrFind, StrFormat, ToString, Type =
  getmetatable, math.floor, newproxy, pcall, string.find, string.format, tostring, type

package.preload['openmw.async'] = function()
  return { callback = function(_, fn) return fn end }
end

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
    texture = function(options) return options end,
    TYPE = { Flex = 'Flex', Image = 'Image', Widget = 'Widget' },
  }
end

package.preload['openmw.util'] = function()
  return {
    clamp = function(value, low, high)
      if value < low then return low end
      if value > high then return high end
      return value
    end,
    color = { rgb = function(r, g, b) return { r = r, g = g, b = b } end },
    vector2 = function(x, y) return { x = x, y = y } end,
  }
end

package.preload['scripts.h3.ui.appearance'] = function()
  return {
    chrome = function(path) return path end,
    token = function(path) return path end,
  }
end

package.preload['scripts.h3.ui.chrome'] = function()
  return {
    frame = function(options)
      return {
        type = 'Widget',
        name = options.name,
        props = options.props,
        events = options.events,
        frame = true,
      }
    end,
    texture = function(value) return { art = value } end,
  }
end

local grid = require 'scripts.h3.components.grid'
local list = require 'scripts.h3.components.list'
local newRegistry = require 'scripts.h3.ui.registry'
local scroll = require 'scripts.h3.components.scroll'
local scrollBody = require 'scripts.h3.components.scrollBody'
local util = require 'openmw.util'

local Vector2 = util.vector2

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, ToString(expected), ToString(actual)), 2)
  end
end

local function assertFails(fn, fragment, message)
  local ok, failure = PCall(fn)
  assert(not ok, StrFormat('%s: did not fail', message))
  assert(StrFind(failure, fragment, 1, true), StrFormat('%s: failed with %s', message, failure))
end

-- The parts of a scroll container, by where the component puts them.
local function parts(layout)
  local viewport, bar = layout.content[1], layout.content[2]
  return {
    viewport = viewport,
    content = viewport.content[1],
    bar = bar,
    buttonStart = bar.content[1],
    track = bar.content[2],
    thumb = bar.content[3],
    buttonEnd = bar.content[4],
  }
end

local function wheel(layout, notches)
  return layout.events.mouseWheel({ delta = notches, position = Vector2(0, 0) }, layout)
end

local function press(target, x, y)
  return target.events.mousePress { button = 1, offset = Vector2(x, y), position = Vector2(x, y) }
end

-- A 200 px viewport over 800 px of content: the track is 200 - 2 * 16 - 2 * 2 = 164 px.
local function tall(options)
  options = options or {}
  options.contentSize = options.contentSize or 800
  options.props = options.props or { size = Vector2(200, 200) }
  return scroll.build(options)
end

local function testConstructionRequiresExtents()
  assertFails(
    function() scroll.build { props = { size = Vector2(200, 200) } } end,
    'requires contentSize',
    'missing contentSize'
  )
  assertFails(
    function() scroll.build { contentSize = 10 } end,
    'requires props.size',
    'missing size'
  )
  assertFails(
    function()
      scroll.build {
        contentSize = 10,
        props = { size = Vector2(200, 200), relativeSize = Vector2(1, 1) },
      }
    end,
    'cannot be relatively sized',
    'relative size'
  )
  assertFails(
    function() tall { direction = 'diagonal' } end,
    'vertical or horizontal',
    'unknown direction'
  )
  assertFails(function() tall { step = 0 } end, 'step must be positive', 'zero step')
  assertFails(
    function() scroll.build { contentSize = 10, props = { size = Vector2(18, 200) } } end,
    'too narrow',
    'no room for the bar'
  )
end

local function testOffsetClampsAtBothEnds()
  assertEqual(scroll.controller(tall { offset = -50 }).offset(), 0, 'negative initial offset')
  assertEqual(scroll.controller(tall { offset = 9999 }).offset(), 600, 'oversized initial offset')

  local layout = tall()
  local controller = scroll.controller(layout)
  assertEqual(controller.maxOffset(), 600, 'max offset is content minus viewport')
  assertEqual(controller.scrollTo(-10), false, 'scrolling above the top does not move')
  assertEqual(controller.scrollTo(5000), true, 'scrolling past the end moves')
  assertEqual(controller.offset(), 600, 'scrolling past the end stops at the end')
  assertEqual(controller.scrollTo(600), false, 'scrolling to the same offset does not move')
  assertEqual(parts(layout).content.props.position.y, -600, 'content sits at minus the offset')
  assertEqual(parts(layout).content.props.position.x, 0, 'content does not move across')
end

local function testShortContentHidesTheBar()
  local layout = tall { contentSize = 120 }
  local found = parts(layout)
  assertEqual(found.bar.props.visible, false, 'bar hidden when the content fits')
  assertEqual(scroll.controller(layout).maxOffset(), 0, 'nothing to scroll')
  assertEqual(found.content.props.size.y, 200, 'content fills the viewport at least')
  assertEqual(wheel(layout, -1), true, 'a wheel turn it cannot use is handed on')

  assertEqual(parts(tall()).bar.props.visible, true, 'bar shown when the content is longer')
  assertEqual(parts(tall { contentSize = 200 }).bar.props.visible, false, 'exact fit hides the bar')
end

local function testThumbFollowsTheExtents()
  local thumbLength, thumbPosition, maxOffset = scroll.thumbMetrics(200, 800, 0, 164)
  assertEqual(thumbLength, 41, 'thumb is the viewport share of the track')
  assertEqual(thumbPosition, 0, 'thumb starts at the top')
  assertEqual(maxOffset, 600, 'max offset')

  thumbLength, thumbPosition = scroll.thumbMetrics(200, 800, 600, 164)
  assertEqual(thumbPosition, 164 - 41, 'thumb ends at the bottom')

  thumbLength, thumbPosition = scroll.thumbMetrics(200, 800, 300, 164)
  assertEqual(thumbPosition, MathFloor((164 - 41) / 2 + 0.5), 'thumb is halfway at half the offset')

  thumbLength = scroll.thumbMetrics(200, 200000, 0, 164)
  assertEqual(thumbLength, 8, 'thumb never shrinks below its minimum')

  thumbLength, thumbPosition = scroll.thumbMetrics(200, 100, 0, 164)
  assertEqual(thumbLength, 0, 'no thumb when the content fits')
  assertEqual(thumbPosition, 0, 'no thumb position when the content fits')

  local layout = tall { offset = 600 }
  local thumb = parts(layout).thumb
  assertEqual(thumb.props.size.y, 41, 'thumb layout length')
  assertEqual(thumb.props.size.x, 12, 'thumb layout breadth')
  assertEqual(thumb.props.position.y, 16 + 2 + 123, 'thumb layout position')
end

local function testWheelMovesByStep()
  local seen = {}
  local layout = tall { step = 30, onScroll = function(offset) seen[#seen + 1] = offset end }
  local controller = scroll.controller(layout)

  assertEqual(wheel(layout, -1), nil, 'a wheel turn it used is not handed on')
  assertEqual(controller.offset(), 30, 'wheel down moves one step')
  wheel(layout, -1)
  assertEqual(controller.offset(), 60, 'second wheel down')
  wheel(layout, 1)
  assertEqual(controller.offset(), 30, 'wheel up moves one step back')
  assertEqual(#seen, 3, 'onScroll called once per move')
  assertEqual(seen[3], 30, 'onScroll receives the offset')

  wheel(layout, 1)
  assertEqual(wheel(layout, 1), true, 'wheel up at the top is handed on')
  assertEqual(#seen, 4, 'no onScroll without a move')

  -- Newer engines send the wheel as a vector.
  layout.events.mouseWheel({ delta = Vector2(0, -1) }, layout)
  assertEqual(controller.offset(), 30, 'vector wheel delta')
end

local function testNestedContainersHandTheWheelOutward()
  local outer = tall { step = 50 }
  local inner = tall { step = 50, contentSize = 300 }
  local outerController, innerController = scroll.controller(outer), scroll.controller(inner)

  -- What the engine does: the parent's handler runs only when the child's returned true.
  local function turn(notches)
    if wheel(inner, notches) == true then wheel(outer, notches) end
  end

  turn(-1)
  turn(-1)
  assertEqual(innerController.offset(), 100, 'inner takes the wheel while it can move')
  assertEqual(outerController.offset(), 0, 'outer does not move meanwhile')

  turn(-1)
  assertEqual(innerController.offset(), 100, 'inner is at its end')
  assertEqual(outerController.offset(), 50, 'outer takes the wheel at the inner limit')

  turn(1)
  assertEqual(innerController.offset(), 50, 'inner takes the wheel back the other way')
  assertEqual(outerController.offset(), 50, 'outer stays')
end

local function testButtonsTrackAndThumb()
  local layout = tall { step = 30 }
  local controller = scroll.controller(layout)
  local found = parts(layout)

  press(found.buttonEnd, 4, 4)
  assertEqual(controller.offset(), 30, 'end arrow moves one step')
  press(found.buttonStart, 4, 4)
  assertEqual(controller.offset(), 0, 'start arrow moves one step back')
  found.buttonEnd.events.mousePress { button = 3, offset = Vector2(4, 4), position = Vector2(4, 4) }
  assertEqual(controller.offset(), 0, 'other buttons do not scroll')

  press(found.track, 6, 150)
  assertEqual(controller.offset(), 200, 'track press below the thumb moves one viewport down')
  press(found.track, 6, 150)
  assertEqual(controller.offset(), 400, 'second track press')
  press(found.track, 6, 3)
  assertEqual(controller.offset(), 200, 'track press above the thumb moves one viewport up')

  -- Thumb travel is 164 - 41 = 123 px for 600 px of offset.
  controller.scrollTo(0)
  found.thumb.events.mousePress { button = 1, position = Vector2(500, 100), offset = Vector2(3, 3) }
  found.thumb.events.mouseMove { button = 1, position = Vector2(900, 141), offset = Vector2(400, 44) }
  assertEqual(controller.offset(), 200, 'thumb drag maps pixels to offset, wherever the pointer is')
  found.thumb.events.mouseMove { button = 1, position = Vector2(900, 1000), offset = Vector2(0, 0) }
  assertEqual(controller.offset(), 600, 'thumb drag clamps at the end')
  found.thumb.events.mouseRelease { button = 1, position = Vector2(0, 0), offset = Vector2(0, 0) }
  found.thumb.events.mouseMove { button = 1, position = Vector2(900, 100), offset = Vector2(0, 0) }
  assertEqual(controller.offset(), 600, 'no drag after release')

  found.thumb.events.mousePress { button = 1, position = Vector2(0, 0), offset = Vector2(0, 0) }
  found.thumb.events.mouseMove { position = Vector2(0, -500), offset = Vector2(0, 0) }
  assertEqual(controller.offset(), 600, 'a move without the button ends the drag')
end

local function testHorizontalSwapsTheAxes()
  local layout = scroll.build {
    direction = 'horizontal',
    contentSize = 1000,
    offset = 100,
    props = { size = Vector2(400, 60) },
  }
  local found = parts(layout)
  assertEqual(found.viewport.props.size.x, 400, 'viewport is as long as the container')
  assertEqual(found.viewport.props.size.y, 60 - 18, 'bar space comes off the height')
  assertEqual(found.content.props.position.x, -100, 'content moves along x')
  assertEqual(found.content.props.size.x, 1000, 'content is contentSize long')
  assertEqual(found.bar.props.position.y, 60 - 16, 'bar sits below the viewport')
  assertEqual(found.buttonStart.props.resource.art, 'scroll.left', 'start arrow art')
  assertEqual(found.buttonEnd.props.resource.art, 'scroll.right', 'end arrow art')

  layout.events.mouseWheel({ delta = Vector2(-1, 0) }, layout)
  assertEqual(scroll.controller(layout).offset(), 136, 'horizontal wheel moves by the default step')
end

local function testContentSizeCanChange()
  local calls = 0
  local layout = tall { offset = 600, onScroll = function() calls = calls + 1 end }
  local controller = scroll.controller(layout)

  controller.setContentSize(500)
  assertEqual(controller.maxOffset(), 300, 'max offset follows the content')
  assertEqual(controller.offset(), 300, 'offset is clamped into the shorter content')
  assertEqual(calls, 1, 'a content change asks for a redraw through onScroll')
  assertFails(function() controller.setContentSize(-1) end, 'non-negative', 'negative content')
end

local function row(index)
  return { type = 'Widget', name = StrFormat('row%d', index), index = index }
end

local function testScrollingListMeasuresItself()
  local rows = {}
  for index = 1, 40 do
    rows[index] = row(index)
  end

  local layout = list {
    scroll = true,
    itemHeight = 20,
    items = rows,
    props = { size = Vector2(200, 200), gap = 2, position = Vector2(5, 5) },
  }
  local controller = scrollBody.controller(layout)
  local body = parts(layout).content.content[1]

  assertEqual(controller.maxOffset(), 40 * 20 + 39 * 2 - 200, 'content length counts rows and gaps')
  assertEqual(body.props.gap, 2, 'flex properties stay on the body')
  assertEqual(body.props.horizontal, false, 'body is a column')
  assertEqual(body.props.position, nil, 'placement stays off the body')
  assertEqual(layout.props.position.x, 5, 'placement goes to the container')
  assertEqual(body.props.size.x, 200 - 18, 'body is as wide as the viewport')
  assertEqual(#body.content, 40, 'every given row is built')
  assertEqual(scrollBody.contentTarget(layout), body, 'children are replaced on the body')
  assertEqual(controller.rowAt(7), rows[7], 'rowAt finds a given row')

  wheel(layout, -1)
  assertEqual(controller.offset(), 44, 'default step is two rows')

  controller.scrollTo(0)
  assertEqual(controller.reveal(3), false, 'a row in view needs no scroll')
  assertEqual(controller.reveal(20), true, 'a row below the view scrolls')
  assertEqual(controller.offset(), 19 * 22 + 20 - 200, 'reveal stops when the row is fully in view')
  assertEqual(controller.reveal(2), true, 'a row above the view scrolls')
  assertEqual(controller.offset(), 22, 'reveal puts an earlier row at the top')

  controller.setItems { row(1), row(2) }
  assertEqual(controller.maxOffset(), 0, 'setItems shortens the content')
  assertEqual(controller.offset(), 0, 'setItems clamps the offset')
  assertEqual(#body.content, 2, 'setItems replaces the rows')

  assertFails(
    function() list { scroll = true, items = rows, props = { size = Vector2(200, 200) } } end,
    'the height of its rows',
    'missing itemHeight'
  )
  assertFails(
    function() list { scroll = true, itemHeight = 20, items = rows } end,
    'requires props.size',
    'missing list size'
  )

  local plain = list { items = rows }
  assertEqual(plain.type, 'Flex', 'a list without scroll is still a Flex')
  assertEqual(scrollBody.contentTarget(plain), plain, 'a plain list holds its own children')
end

---Rows of 20, 36, 20, 36...
---@param index integer
---@return number
local function unevenHeight(index) return index % 2 == 1 and 20 or 36 end

local function testRowsOfDifferentHeights()
  local layout = list {
    scroll = true,
    itemHeight = unevenHeight,
    itemCount = 100,
    renderItem = row,
    props = { size = Vector2(200, 200), gap = 4 },
  }
  local controller = scrollBody.controller(layout)
  local body = parts(layout).content.content[1]
  local total = 50 * (20 + 36) + 99 * 4
  assertEqual(controller.maxOffset(), total - 200, 'the content is as long as its rows and gaps')

  for offset = 0, controller.maxOffset() do
    controller.scrollTo(offset)
    local first, last = controller.builtRange()
    local top = 0
    for index = 1, first - 1 do
      top = top + unevenHeight(index) + 4
    end
    assertEqual(body.props.position.y, top, 'the body starts at its first row')
    assert(top <= offset, 'nothing is missing at the top')
    for index = first, last do
      top = top + unevenHeight(index) + 4
    end
    assert(top >= offset + 200 or last == 100, 'nor at the bottom')
    assert(last - first <= 8 + 8, 'and no more is built than is needed')
  end

  controller.scrollTo(0)
  assertEqual(controller.reveal(20), true, 'a row below the view scrolls')
  assertEqual(controller.offset(), 10 * 56 + 19 * 4 - 200, 'until all of it shows')
  controller.reveal(2)
  assertEqual(controller.offset(), 24, 'a row above the view goes to the top')

  controller.setItemCount(1)
  assertEqual(controller.maxOffset(), 0, 'fewer rows are measured again')
  controller.setItemCount(0)
  assertEqual(#body.content, 0, 'and none are none')

  assertFails(function()
    list {
      scroll = true,
      itemHeight = function() return 0 end,
      items = { row(1) },
      props = { size = Vector2(9, 9) },
    }
  end, 'positive number', 'a row without a height')
end

local function testWindowedListBuildsOnlyTheView()
  local built, renders = {}, 0
  local layout = list {
    scroll = true,
    itemHeight = 20,
    itemCount = 10000,
    renderItem = function(index)
      renders = renders + 1
      built[index] = (built[index] or 0) + 1
      return row(index)
    end,
    props = { size = Vector2(200, 200) },
  }
  local controller = scrollBody.controller(layout)
  local body = parts(layout).content.content[1]

  -- Ten rows fit; four more are built past each end.
  local limit = 10 + 1 + 2 * 4
  local first, last = controller.builtRange()
  assertEqual(first, 1, 'first built row at the top')
  assertEqual(last, 14, 'view plus overscan at the top')
  assertEqual(#body.content, 14, 'body holds only the built rows')
  assertEqual(controller.maxOffset(), 10000 * 20 - 200, 'content length counts every row')

  local seed = 12345
  for _ = 1, 1000 do
    seed = (seed * 1103515245 + 12345) % 2147483648
    local offset = seed % (controller.maxOffset() + 1)
    controller.scrollTo(offset)

    first, last = controller.builtRange()
    local count = last - first + 1
    assert(count <= limit, StrFormat('built %d rows at offset %d', count, offset))
    assertEqual(#body.content, count, 'body matches the built range')

    local top = MathFloor(offset / 20) + 1
    assert(first <= top and last >= top, 'the row at the top of the view is built')
    assertEqual(controller.rowAt(top).index, top, 'the row under an offset is the right item')
    assertEqual(body.content[top - first + 1].index, top, 'the body holds it in order')
    assertEqual(body.props.position.y, (first - 1) * 20, 'the body starts at its first row')
    assertEqual(controller.rowAt(first - 1), nil, 'rows outside the range are not kept')
  end

  -- A row that stays in range keeps its layout table, and with it its hover and selection.
  controller.scrollTo(2000)
  local kept = controller.rowAt(105)
  local before = renders
  controller.scrollTo(2100)
  assertEqual(controller.rowAt(105), kept, 'a row still in range is not rebuilt')
  assert(renders - before <= 9, 'only the rows that came into range were built')

  controller.scrollTo(2110)
  assertEqual(renders - before <= 9, true, 'a move inside the built range builds nothing')

  controller.setItemCount(5)
  assertEqual(controller.maxOffset(), 0, 'fewer items shorten the content')
  first, last = controller.builtRange()
  assertEqual(last, 5, 'the range shrinks to the items')
  assertEqual(#body.content, 5, 'the body shrinks to the items')

  before = renders
  controller.refresh()
  assertEqual(renders - before, 5, 'refresh rebuilds the rows in view')

  controller.setItemCount(0)
  assertEqual(#body.content, 0, 'no items leave no rows behind')
  controller.setItemCount(5)
  assertEqual(#body.content, 5, 'and they come back')

  assertFails(
    function() controller.setItems {} end,
    'builds its own rows',
    'setItems on a windowed list'
  )
  assertFails(
    function()
      list { scroll = true, itemHeight = 20, renderItem = row, props = { size = Vector2(9, 9) } }
    end,
    'requires itemCount',
    'renderItem without itemCount'
  )
end

local function testWindowedGridBuildsRows()
  local layout = grid {
    scroll = true,
    rowHeight = 40,
    rowGap = 4,
    columns = 4,
    itemCount = 1002,
    renderItem = row,
    props = { size = Vector2(200, 200) },
  }
  local controller = scrollBody.controller(layout)
  local body = parts(layout).content.content[1]

  -- 1002 items in fours make 251 rows, the last with two.
  assertEqual(controller.maxOffset(), 251 * 40 + 250 * 4 - 200, 'content length counts grid rows')
  assertEqual(#body.content[1].content, 4, 'a full row holds four items')
  assertEqual(body.content[1].content[4].index, 4, 'items fill a row in order')

  controller.scrollTo(controller.maxOffset())
  local _, last = controller.builtRange()
  assertEqual(last, 251, 'the last row is built at the end')
  assertEqual(#controller.rowAt(251).content, 2, 'the last row holds the remainder')
  assertEqual(controller.rowAt(251).content[2].index, 1002, 'the last item is the last index')

  local static = {}
  for index = 1, 10 do
    static[index] = row(index)
  end
  local given = grid {
    scroll = true,
    rowHeight = 40,
    columns = 4,
    items = static,
    props = { size = Vector2(200, 60) },
  }
  assertEqual(scrollBody.controller(given).maxOffset(), 3 * 40 - 60, 'a given grid counts its rows')

  assertEqual(grid({ columns = 2, items = static }).type, 'Flex', 'a grid without scroll is a Flex')
end

local function testWheelPassesHoverToTheRowUnderThePointer()
  local log = {}
  local function hoverRow(index)
    local layout = row(index)
    layout.events = {
      focusGain = function() log[#log + 1] = StrFormat('gain %d', index) end,
      focusLoss = function() log[#log + 1] = StrFormat('loss %d', index) end,
    }
    return layout
  end

  local layout = list {
    scroll = true,
    itemHeight = 20,
    itemCount = 500,
    renderItem = hoverRow,
    props = { size = Vector2(200, 200) },
  }

  -- No pointer seen yet: nothing to derive.
  layout.events.mouseWheel({ delta = -1, position = Vector2(350, 345) }, layout)
  assertEqual(#log, 0, 'no hover without a pointer position')
  scrollBody.controller(layout).scrollTo(0)

  -- The container's corner is at (300, 300) on screen; the pointer rests 45 px down, on row 3.
  assertEqual(
    layout.events.mouseMove({ position = Vector2(350, 345), offset = Vector2(50, 45) }, layout),
    true,
    'pointer moves are still handed to the parent'
  )
  layout.events.mouseWheel({ delta = -1, position = Vector2(350, 345) }, layout)
  assertEqual(log[1], 'gain 5', 'the row that arrived under the pointer gains hover')

  layout.events.mouseWheel({ delta = -1, position = Vector2(350, 345) }, layout)
  assertEqual(log[2], 'loss 5', 'the row that left loses hover')
  assertEqual(log[3], 'gain 7', 'the next row gains hover')

  layout.events.mouseWheel({ delta = 1, position = Vector2(350, 345) }, layout)
  layout.events.mouseWheel({ delta = 1, position = Vector2(350, 345) }, layout)
  local count = #log
  assertEqual(
    layout.events.mouseWheel({ delta = 1, position = Vector2(350, 345) }, layout),
    true,
    'the scroll container still decides whether the wheel is handed on'
  )
  assertEqual(#log, count, 'no hover change without a move')
end

local function testRegistryFindsTheContentAndTheHandle()
  local registry = newRegistry {
    scroll = {
      builder = scroll.build,
      invalidateOn = 'onScroll',
      contentTarget = function(layout) return scroll.controller(layout).content end,
      controller = scroll.controller,
      slots = {
        root = { props = 'props', external = 'external' },
        thumb = { props = 'thumbProps' },
      },
    },
    list = {
      builder = list,
      invalidateOn = 'onScroll',
      contentTarget = scrollBody.contentTarget,
      controller = scrollBody.controller,
      slots = { root = { props = 'props', external = 'external' } },
    },
  }

  local invalidations = 0
  local function invalidate() invalidations = invalidations + 1 end

  local built = registry.build(
    'scroll',
    { contentSize = 800, props = { size = Vector2(200, 200) } },
    {},
    nil,
    nil,
    invalidate
  )
  assertEqual(
    registry.contentTarget(built),
    parts(built).content,
    'scroll names its content widget'
  )
  registry.controller(built).scrollTo(100)
  assertEqual(invalidations, 1, 'a scroll invalidates the scope that built it')
  registry.controller(built).scrollTo(100)
  assertEqual(invalidations, 1, 'no invalidation without a move')

  local rows = { row(1), row(2), row(3) }
  local plain = registry.build('list', { items = rows }, {}, nil, nil, invalidate)
  assertEqual(registry.contentTarget(plain), plain, 'a plain list is its own content target')
  assertEqual(registry.controller(plain), nil, 'a plain list has no handle')

  local scrolling = registry.build(
    'list',
    { scroll = true, itemHeight = 20, items = rows, props = { size = Vector2(200, 40) } },
    {},
    nil,
    nil,
    invalidate
  )
  assertEqual(
    registry.contentTarget(scrolling),
    parts(scrolling).content.content[1],
    'a scrolling list names its body'
  )
  assert(registry.controller(scrolling).reveal, 'a scrolling list has the row functions')

  local outsider = { content = {} }
  assertEqual(registry.contentTarget(outsider), outsider, 'a foreign layout is its own target')
  assertEqual(registry.controller(outsider), nil, 'a foreign layout has no handle')
end

testConstructionRequiresExtents()
testOffsetClampsAtBothEnds()
testShortContentHidesTheBar()
testThumbFollowsTheExtents()
testWheelMovesByStep()
testNestedContainersHandTheWheelOutward()
testButtonsTrackAndThumb()
testHorizontalSwapsTheAxes()
testContentSizeCanChange()
testScrollingListMeasuresItself()
testRowsOfDifferentHeights()
testWindowedListBuildsOnlyTheView()
testWindowedGridBuildsRows()
testWheelPassesHoverToTheRowUnderThePointer()
testRegistryFindsTheContentAndTheHandle()

print 'H3UI scroll tests passed'
