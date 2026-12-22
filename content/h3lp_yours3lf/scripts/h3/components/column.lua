---@omw-context menu|player

local ui = require 'openmw.ui'

local Assert, Next, Type = assert, next, type

local UiContent, UiType = ui.content, ui.TYPE

local EmptyOptions = {}

---@param options H3.ColumnOptions
---@return openmw.ui.Content|openmw.ui.LayoutOrElement[]?
local function collectChildren(options)
  local explicit = options.content or options.children
  if #options == 0 then return explicit end
  Assert(not explicit, 'H3 column accepts array children or children/content, not both')
  local result = {}
  for index = 1, #options do
    result[index] = options[index]
  end
  return result
end

---@param options? H3.ColumnOptions
---@return openmw.ui.Layout
local function column(options)
  options = options or EmptyOptions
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
  local gap = options.gap
  if gap then
    Assert(Type(gap) == 'number' and gap >= 0, 'H3 column gap must be a non-negative number')
    if gap > 0 then props.gap = gap end
  end
  local layout = {
    type = UiType.Flex,
    name = options.name,
    props = props,
    external = external,
    events = options.events,
    userData = options.userData,
    template = options.template,
  }
  local children = collectChildren(options)
  if children then layout.content = UiContent(children) end
  return layout
end

return column
