---@omw-context menu|player

---Shared scrolling body for H3 UI collections whose row heights are known before they are built.
---@module 'scripts.h3.components.scrollBody'

local ui = require 'openmw.ui'
local util = require 'openmw.util'

local eventHandlers = require 'scripts.h3.components.eventHandlers'
local scroll = require 'scripts.h3.components.scroll'

local Assert, MathCeil, MathFloor, MathMax, MathMin, Next, SetMetatable, Type =
  assert, math.ceil, math.floor, math.max, math.min, next, setmetatable, type

local UiContent, UtilVector2 = ui.content, util.vector2

local DefaultOverscan = 4

-- Flex properties stay on the body that lays the rows out; the rest place the scroll container.
local BodyProps = { horizontal = true, gap = true, align = true, arrange = true, wrap = true }

---@type table<openmw.ui.Layout, H3.CollectionScroller>
local Controllers = SetMetatable({}, { __mode = 'k' })
-- The controllers of collections that are part of another layout, by that layout.
---@type table<openmw.ui.Layout, H3.CollectionScroller>
local Shared = SetMetatable({}, { __mode = 'k' })

---@param props? table
---@return table rootProps
---@return table bodyProps
local function splitProps(props)
  local rootProps, bodyProps = {}, {}
  if props then
    for key, value in Next, props do
      if BodyProps[key] then
        bodyProps[key] = value
      else
        rootProps[key] = value
      end
    end
  end
  return rootProps, bodyProps
end

---Wrap a column of rows in a scroll container. The rows share one height, or `spec.rowHeight` gives
---the height of each.
---With `spec.renderRow` only the rows in view, and `overscan` more on each side, are built; they are
---replaced as the view moves, and a row that stays in range keeps its layout.
---@param options table The collection's options: scroll, offset, step, onScroll, overscan and the common fields.
---@param spec H3.ScrollBodySpec
---@return openmw.ui.Layout
local function wrap(options, spec)
  local rowHeight, gap, body = spec.rowHeight, spec.gap or 0, spec.body
  local heightOf = Type(rowHeight) == 'function' and rowHeight or nil
  Assert(
    heightOf or Type(rowHeight) == 'number' and rowHeight > 0,
    'H3 scrolling collection requires the height of its rows'
  )

  local renderRow = spec.renderRow
  local rowCount = spec.rowCount
  Assert(
    Type(rowCount) == 'number' and rowCount >= 0 and rowCount == MathFloor(rowCount),
    'H3 scrolling collection row count must be a non-negative integer'
  )

  local overscan = options.overscan or DefaultOverscan
  Assert(
    Type(overscan) == 'number' and overscan >= 0 and overscan == MathFloor(overscan),
    'H3 scrolling collection overscan must be a non-negative integer'
  )

  local size = spec.rootProps.size
  Assert(size, 'H3 scrolling collection requires props.size in pixels')
  local viewLength = size.y

  local pitch = not heightOf and rowHeight + gap or nil
  local onScroll = options.onScroll

  -- Where each row starts, and where one more would, when their heights differ.
  ---@type number[]
  local starts

  ---@return nil
  local function measure()
    if not heightOf then return end

    starts = { 0 }
    for index = 1, rowCount do
      local height = heightOf(index)
      Assert(
        Type(height) == 'number' and height > 0,
        'H3 scrolling collection row height must be a positive number'
      )
      starts[index + 1] = starts[index] + height + gap
    end
  end

  ---@param index integer
  ---@return number
  local function startOf(index)
    if pitch then return (index - 1) * pitch end
    return starts[index]
  end

  ---The row at a distance from the start of the first. Past the last row it is one that is not there.
  ---@param along number
  ---@return integer
  local function indexAt(along)
    if pitch then return MathFloor(along / pitch) + 1 end

    local low, high = 1, rowCount + 1
    while low < high do
      local middle = MathCeil((low + high) / 2)
      if starts[middle] <= along then
        low = middle
      else
        high = middle - 1
      end
    end
    return low
  end

  ---@return number
  local function contentLength() return MathMax(startOf(rowCount + 1) - gap, 0) end

  measure()

  -- Windowed rows: every built row by index, and the range the body currently shows.
  local built, firstBuilt, lastBuilt = {}, 1, 0
  local staticRows = spec.rows

  ---@param offset number
  ---@return integer first
  ---@return integer last
  local function visibleRange(offset)
    local first, last = indexAt(offset), indexAt(offset + viewLength)
    if last > 1 and startOf(last) >= offset + viewLength then last = last - 1 end
    return MathMax(first, 1), MathMin(last, rowCount)
  end

  ---@param offset number
  ---@param force? boolean
  ---@return nil
  local function window(offset, force)
    if not renderRow then return end

    local first, last = visibleRange(offset)
    if not force and first >= firstBuilt and last <= lastBuilt then return end

    first, last = MathMax(first - overscan, 1), MathMin(last + overscan, rowCount)

    local rows, kept = {}, {}
    for index = first, last do
      local row = built[index] or renderRow(index)
      kept[index] = row
      rows[#rows + 1] = row
    end

    built, firstBuilt, lastBuilt = kept, first, last
    body.content = UiContent(rows)
    body.props.position = UtilVector2(0, startOf(first))
  end

  ---@param index integer
  ---@return openmw.ui.LayoutOrElement?
  local function rowAt(index)
    if renderRow then return built[index] end
    return staticRows and staticRows[index]
  end

  -- The engine notices what is under the pointer only when the pointer moves. A wheel turn moves
  -- the rows under a still pointer, so the row that gained it is told here and the row that lost
  -- it is released. The pointer's place inside the container comes from the last move seen.
  local originY, hovered

  ---@param row? openmw.ui.LayoutOrElement
  ---@param name string
  ---@return nil
  local function tell(row, name)
    local layout = row
    if Type(row) == 'userdata' then
      ---@cast row openmw.ui.Element
      layout = row.layout
    end
    ---@cast layout openmw.ui.Layout?
    local handler = layout and layout.events and layout.events[name]
    if handler then handler(nil, layout) end
  end

  ---@param index? integer
  ---@return nil
  local function hover(index)
    local row = index and rowAt(index) or nil
    if row == hovered then return end

    tell(hovered, 'focusLoss')
    hovered = row
    tell(row, 'focusGain')
  end

  local controller

  ---The row at a height on screen, from the pointer's last known place inside the container.
  ---@param positionY number
  ---@return integer?
  local function indexUnder(positionY)
    local along = positionY - originY + controller.offset()
    local index = indexAt(along)
    if along < 0 or index > rowCount or along >= startOf(index + 1) - gap then return end
    return index
  end

  ---@param offset number
  ---@return nil
  local function scrolled(offset)
    window(offset)
    if onScroll then onScroll(offset) end
  end

  local events = {}
  if options.events then
    for name, callback in Next, options.events do
      events[name] = callback
    end
  end

  eventHandlers.add(
    events,
    'mouseMove',
    ---@param event? openmw.ui.MouseEvent
    ---@return boolean?
    function(event)
      if not event then return true end

      originY = event.position.y - event.offset.y

      -- The pointer moved, so the engine is tracking it again. A row that was told it had the
      -- pointer after a wheel turn is released unless the pointer is still on it; the engine
      -- never thought that row had it and would not release it.
      if hovered then
        local index = indexUnder(event.position.y)
        if not index or rowAt(index) ~= hovered then tell(hovered, 'focusLoss') end
        hovered = nil
      end
      return true
    end
  )

  if spec.hoverRows then
    -- Runs after the scroll container's own wheel handler, and leaves its answer alone.
    eventHandlers.add(
      events,
      'mouseWheel',
      ---@param event? openmw.ui.MouseEvent
      ---@return nil
      function(event)
        if not event or not originY then return end

        hover(indexUnder(event.position.y))
      end
    )
  end

  body.props.size = UtilVector2(size.x - scroll.barSpace, 0)

  local layout = scroll.build {
    name = options.name,
    props = spec.rootProps,
    external = options.external,
    events = events,
    userData = options.userData,
    template = options.template,
    contentSize = contentLength(),
    offset = options.offset,
    step = options.step or pitch and 2 * pitch or nil,
    onScroll = scrolled,
    viewportProps = options.viewportProps,
    trackProps = options.trackProps,
    thumbProps = options.thumbProps,
    buttonStartProps = options.buttonStartProps,
    buttonEndProps = options.buttonEndProps,
    children = { body },
  }

  local inner = Assert(scroll.controller(layout))
  window(inner.offset(), true)

  controller = {
    content = body,
    offset = inner.offset,
    maxOffset = inner.maxOffset,
    scrollTo = inner.scrollTo,
    setContentSize = inner.setContentSize,
    rowAt = rowAt,
    builtRange = function() return firstBuilt, lastBuilt end,
    rowCount = function() return rowCount end,
    windowed = renderRow ~= nil,
    setItemCount = function(count)
      Assert(
        Type(count) == 'number' and count >= 0 and count == MathFloor(count),
        'H3 scrolling collection item count must be a non-negative integer'
      )
      rowCount = spec.rowsFor and spec.rowsFor(count) or count
      measure()
      -- One less than an empty range, so that going down to no rows still clears the ones shown.
      built, firstBuilt, lastBuilt, hovered = {}, 1, -1, nil
      inner.setContentSize(contentLength())
    end,
    setItems = function(items)
      Assert(not renderRow, 'H3 scrolling collection builds its own rows; use setItemCount')
      Assert(not spec.rowsFor, 'H3 scrolling grid cannot take new rows; rebuild it')
      staticRows, rowCount, hovered = items, #items, nil
      measure()
      body.content = UiContent(items)
      inner.setContentSize(contentLength())
    end,
    refresh = function()
      built, firstBuilt, lastBuilt, hovered = {}, 1, 0, nil
      window(inner.offset(), true)
      if onScroll then onScroll(inner.offset()) end
    end,
    reveal = function(index)
      local top, bottom = startOf(index), startOf(index + 1) - gap
      local offset = inner.offset()
      if top < offset then return inner.scrollTo(top) end
      if bottom > offset + viewLength then return inner.scrollTo(bottom - viewLength) end
      return false
    end,
  }
  Controllers[layout] = controller

  return layout
end

---@param layout openmw.ui.Layout
---@return H3.CollectionScroller?
local function controller(layout) return Controllers[layout] end

---Let a layout answer for a scrolling collection inside it.
---@param owner openmw.ui.Layout
---@param layout openmw.ui.Layout
---@return nil
local function share(owner, layout) Shared[owner] = Controllers[layout] end

---@param owner openmw.ui.Layout
---@return H3.CollectionScroller?
local function shared(owner) return Shared[owner] end

---The body of a scrolling collection and its rows by index, for focus to walk. A body that builds
---its rows on demand holds only some of them, so focus asks for the row it wants.
---@param layout openmw.ui.Layout
---@return openmw.ui.Layout? body
---@return H3UI.FocusRows? rows
local function rows(layout)
  local found = Controllers[layout]
  if not found then return end

  return found.content,
    {
      count = found.rowCount,
      first = function()
        if not found.windowed then return 1 end
        return (found.builtRange())
      end,
      ensure = function(index)
        found.reveal(index)
        return found.rowAt(index)
      end,
    }
end

---@param layout openmw.ui.Layout
---@return openmw.ui.Layout
local function contentTarget(layout)
  local found = Controllers[layout]
  return found and found.content or layout
end

return {
  wrap = wrap,
  splitProps = splitProps,
  controller = controller,
  contentTarget = contentTarget,
  rows = rows,
  share = share,
  shared = shared,
}
