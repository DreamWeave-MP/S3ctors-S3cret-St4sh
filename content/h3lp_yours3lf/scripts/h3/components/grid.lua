---@omw-context menu|player

local ui = require 'openmw.ui'

local Assert, MathCeil, MathFloor, MathMin, Next, Type =
  assert, math.ceil, math.floor, math.min, next, type

local UiContent, UiType = ui.content, ui.TYPE
local EmptyOptions, EmptyItems = {}, {}

---Build a grid as a vertical Flex of horizontal Flex rows.
---Allocates fresh layout, props, external, and content tables for the grid and each row. `items` are not
---copied; callers own child layout mutation and any mounted elements.
---@param options? H3.GridOptions
---@return openmw.ui.Layout
local function grid(options)
  options = options or EmptyOptions

  local columns = options.columns or 1
  local columnGap = options.columnGap
  local rowGap = options.rowGap
  Assert(
    Type(columns) == 'number' and columns >= 1 and columns == MathFloor(columns),
    'H3 grid columns must be a positive integer'
  )
  Assert(
    columnGap == nil or Type(columnGap) == 'number' and columnGap >= 0,
    'H3 grid columnGap must be a non-negative number'
  )
  Assert(
    rowGap == nil or Type(rowGap) == 'number' and rowGap >= 0,
    'H3 grid rowGap must be a non-negative number'
  )

  ---@return openmw.ui.Layout
  local function newRow()
    local rowProps = {}
    if options.rowProps then
      for key, value in Next, options.rowProps do
        rowProps[key] = value
      end
    end
    rowProps.horizontal = true
    if columnGap and columnGap > 0 then rowProps.gap = columnGap end
    return { type = UiType.Flex, props = rowProps, content = UiContent {} }
  end

  local rows = {}
  local row
  local items = options.items or EmptyItems
  local renderItem = options.scroll and options.renderItem or nil
  if not renderItem then
    for index = 1, #items do
      local item = items[index]
      if (index - 1) % columns == 0 then
        row = newRow()
        rows[#rows + 1] = row
      end
      row.content:add(item)
    end
  end

  if options.scroll then
    -- Required here so that a plain grid needs none of the scroll container's dependencies.
    local scrollBody = require 'scripts.h3.components.scrollBody'

    local rootProps, bodyProps = scrollBody.splitProps(options.props)
    bodyProps.horizontal = false
    if rowGap and rowGap > 0 then bodyProps.gap = rowGap end

    local itemCount = #items
    local renderRow
    if renderItem then
      Assert(Type(renderItem) == 'function', 'H3 grid renderItem must be a function')
      Assert(Type(options.itemCount) == 'number', 'H3 grid renderItem requires itemCount')
      itemCount = options.itemCount --[[@as integer]]

      ---@param rowIndex integer
      ---@return openmw.ui.Layout
      renderRow = function(rowIndex)
        local built = newRow()
        local first = (rowIndex - 1) * columns + 1
        for index = first, MathMin(first + columns - 1, itemCount) do
          built.content:add(renderItem(index))
        end
        return built
      end
    end

    ---@param count integer
    ---@return integer
    local function rowsFor(count)
      itemCount = count
      return MathCeil(count / columns)
    end

    return scrollBody.wrap(options, {
      rowHeight = options.rowHeight,
      gap = bodyProps.gap,
      rowCount = rowsFor(itemCount),
      rowsFor = rowsFor,
      rootProps = rootProps,
      rows = rows,
      renderRow = renderRow,
      body = { type = UiType.Flex, props = bodyProps, content = UiContent(rows) },
    })
  end

  local props = {}
  if options.props then
    for key, value in Next, options.props do
      props[key] = value
    end
  end
  local external
  if options.external then
    external = {}
    for key, value in Next, options.external do
      external[key] = value
    end
  end

  props.horizontal = false
  if rowGap and rowGap > 0 then props.gap = rowGap end

  return {
    type = UiType.Flex,
    name = options.name,
    props = props,
    external = external,
    events = options.events,
    userData = options.userData,
    template = options.template,
    content = UiContent(rows),
  }
end

return grid
