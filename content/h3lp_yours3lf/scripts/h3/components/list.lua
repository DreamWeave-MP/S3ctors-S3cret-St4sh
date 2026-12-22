---@omw-context menu|player

local ui = require 'openmw.ui'

local Assert, Next, Type = assert, next, type

local UiContent, UiType = ui.content, ui.TYPE

local EmptyOptions, EmptyContent = {}, {}

---A list whose rows share one height, inside a scroll container.
---@param options H3.ListOptions
---@param children openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@return openmw.ui.Layout
local function scrollingList(options, children)
  -- Required here so that a plain list needs none of the scroll container's dependencies.
  local scrollBody = require 'scripts.h3.components.scrollBody'

  local rootProps, bodyProps = scrollBody.splitProps(options.props)
  bodyProps.horizontal = false

  local renderItem = options.renderItem
  ---@type integer?
  local rowCount = #children
  if renderItem then
    Assert(Type(renderItem) == 'function', 'H3 list renderItem must be a function')
    Assert(Type(options.itemCount) == 'number', 'H3 list renderItem requires itemCount')
    rowCount = options.itemCount
    children = EmptyContent
  end

  return scrollBody.wrap(options, {
    rowHeight = options.itemHeight,
    gap = bodyProps.gap,
    rowCount = rowCount,
    rootProps = rootProps,
    rows = children,
    renderRow = renderItem,
    hoverRows = true,
    body = { type = UiType.Flex, props = bodyProps, content = UiContent(children) },
  })
end

---Build a vertical list Flex layout.
---Allocates fresh layout, props, external, and content tables. Items are passed through as
---child layouts; callers own item identity, events, and later Element updates.
---With `scroll` the Flex sits inside a scroll container, and with `renderItem` only the rows in view
---are built.
---@param options? H3.ListOptions
---@return openmw.ui.Layout
local function list(options)
  options = options or EmptyOptions

  local children = options.content or options.children or options.items
  children = children or EmptyContent

  if options.scroll then return scrollingList(options, children) end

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

  return {
    type = UiType.Flex,
    name = options.name,
    props = props,
    external = external,
    events = options.events,
    userData = options.userData,
    template = options.template,
    content = UiContent(children),
  }
end

return list
