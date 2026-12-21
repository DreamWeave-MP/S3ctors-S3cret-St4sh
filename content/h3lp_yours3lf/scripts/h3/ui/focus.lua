---@omw-context menu|player

---Focus order for H3 UI surfaces. Lua cannot read where the engine placed a widget, so order and
---direction come from the layouts H3 generated: declaration order, and the rows and columns that
---hold each control.
---@module 'scripts.h3.ui.focus'

local ui = require 'openmw.ui'

local Type = type

local FlexType = ui.TYPE.Flex

---@param layout openmw.ui.Layout
---@return 'horizontal'|'vertical'|'none'
local function axisOf(layout)
  if layout.type ~= FlexType then return 'none' end
  if layout.props and layout.props.horizontal then return 'horizontal' end
  return 'vertical'
end

---Every control under a root that can take focus, in layout order, each with the containers that
---hold it from the root down. A control is one stop: its own children are not searched. A nested
---Element is searched through its layout, and a hidden layout is skipped with all it holds.
---@param root openmw.ui.Layout
---@param registry H3UI.Registry
---@return H3UI.FocusEntry[]
local function collect(root, registry)
  local entries = {}

  ---@param layout openmw.ui.Layout
  ---@param chain H3UI.FocusStep[]
  ---@return nil
  local function visit(layout, chain)
    local props = layout.props
    if props and props.visible == false then return end

    local record = registry.focusable(layout)
    if record then
      entries[#entries + 1] = { layout = layout, record = record, chain = chain }
      return
    end

    local content = layout.content
    if not content then return end

    local virtual = registry.rows(layout)
    local first = virtual and virtual.first() or 1

    for position = 1, #content do
      local child = content[position]
      -- A nested Element stands for the layout it was created from.
      local inner = Type(child) ~= 'table' and child.layout or nil
      if inner then child = inner end

      if Type(child) == 'table' then
        local index = first + position - 1
        local nextChain = {}
        for depth = 1, #chain do
          nextChain[depth] = chain[depth]
        end
        nextChain[#nextChain + 1] = {
          container = layout,
          index = index,
          key = not virtual and child.name or index,
          rows = virtual,
        }
        visit(child, nextChain)
      end
    end
  end

  visit(root, {})

  return entries
end

return {
  axisOf = axisOf,
  collect = collect,
}
