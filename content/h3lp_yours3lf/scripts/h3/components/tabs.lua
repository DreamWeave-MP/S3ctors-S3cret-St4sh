---@omw-context menu|player

local ui = require 'openmw.ui'
local util = require 'openmw.util'

local appearance = require 'scripts.h3.ui.appearance'
local button = require 'scripts.h3.components.button'
local divider = require 'scripts.h3.components.divider'
local intents = require 'scripts.h3.components.intents'
local pointer = require 'scripts.h3.components.pointer'
local row = require 'scripts.h3.components.row'
local surface = require 'scripts.h3.ui.surface'

local Assert, MathFloor, MathMax, MathMin, Next, StrFormat, Type =
  assert, math.floor, math.max, math.min, next, string.format, type

local UiType, UtilVector2 = ui.TYPE, util.vector2

local EmptyOptions, EmptyItems = {}, {}

-- A joined tab is a cell with nothing of its own drawn around it.
local CellTemplate = { type = UiType.Widget }

---@param item string|H3.TabItem
---@return string
local function itemLabel(item)
  if Type(item) == 'table' then
    ---@cast item H3.TabItem
    return item.label
  end

  ---@cast item string
  return item
end

---@param target table
---@param base? table
---@param overrides? table
---@return table
local function mergeInto(target, base, overrides)
  for key in Next, target do
    target[key] = nil
  end

  if base then
    for key, value in Next, base do
      target[key] = value
    end
  end

  if overrides then
    for key, value in Next, overrides do
      target[key] = value
    end
  end

  return target
end

---Lay tabs out as the cells of one thinly framed box, a line of the same frame between them.
---@param options H3.TabsOptions
---@param cells openmw.ui.Layout[]
---@return openmw.ui.Layout
local function joinedBox(options, cells)
  local skin = appearance.chrome 'frame.thin'
  local size, line = options.props.size, skin.thickness
  local height = size.y - 2 * line
  local room = size.x - 2 * line - MathMax(#cells - 1, 0) * line

  local children, left = {}, line
  for index = 1, #cells do
    if index > 1 then
      children[#children + 1] = divider {
        name = StrFormat('divider_%s', index - 1),
        orientation = 'vertical',
        textured = true,
        length = height,
        props = { position = UtilVector2(left, line) },
      }
      left = left + line
    end

    -- Widths are whole pixels, and together they fill the box.
    local width = MathFloor(room * index / #cells) - MathFloor(room * (index - 1) / #cells)
    local cell = cells[index]
    cell.props.position = UtilVector2(left, line)
    cell.props.size = UtilVector2(width, height)
    children[#children + 1] = cell
    left = left + width
  end

  return surface.build {
    skin = skin,
    tint = appearance.token 'color.chromeBorder',
    alpha = appearance.token 'transparency.chrome',
    name = options.name,
    props = mergeInto({}, options.props),
    external = options.external,
    events = options.events,
    userData = options.userData,
    content = children,
  }
end

---@param options? H3.TabsOptions
---@return openmw.ui.Layout
local function tabs(options)
  options = options or EmptyOptions

  local items = options.items or EmptyItems
  local selected = MathFloor(options.selected or 1)
  selected = MathMax(1, MathMin(selected, MathMax(#items, 1)))

  local selectedPrefix, selectedSuffix = options.selectedPrefix or '', options.selectedSuffix or ''
  local joined = options.joined == true
  Assert(
    not joined or options.props and options.props.size,
    'H3 joined tabs require props.size in pixels'
  )
  local onPointer, onSelect = options.onPointer, options.onSelect
  local children = {}
  local baseButtonProps = {}
  local baseLabelProps = {}
  local focused = false
  -- What the pointer does to each tab.
  ---@type table<integer, 'hover'|'pressed'>
  local pointers = {}

  ---@param target table
  ---@param base table
  ---@param overrides? table
  ---@param enabled boolean
  ---@return nil
  local function applyOverrides(target, base, overrides, enabled)
    if not overrides then return end

    for key, value in Next, overrides do
      target[key] = enabled and value or base[key]
    end
  end

  ---@param layout openmw.ui.Layout
  ---@param index integer
  ---@param isSelected boolean
  ---@return nil
  local function setTabState(layout, index, isSelected)
    local label = itemLabel(items[index])
    if isSelected then label = StrFormat('%s%s%s', selectedPrefix, label, selectedSuffix) end

    local labelTextLayout = Assert(pointer.labelOf(layout))
    applyOverrides(layout.props, baseButtonProps[index], options.selectedProps, isSelected)
    applyOverrides(
      labelTextLayout.props,
      baseLabelProps[index],
      options.selectedLabelProps,
      isSelected
    )

    labelTextLayout.props.text = label

    -- The selected tab shows focus, and each shows the pointer. A theme rule cannot: this function
    -- rewrites the same colour whenever the selection changes.
    local selectedLabelProps = options.selectedLabelProps
    local color = baseLabelProps[index].textColor
    if isSelected and focused then
      color = appearance.token 'color.textPressed'
    elseif pointers[index] then
      local pressed = pointers[index] == 'pressed'
      color = appearance.token(
        isSelected and (pressed and 'color.activePressed' or 'color.activeHover')
          or pressed and 'color.textPressed'
          or 'color.textHover'
      )
    elseif isSelected then
      color = selectedLabelProps and selectedLabelProps.textColor or appearance.token 'color.active'
    end
    labelTextLayout.props.textColor = color
  end

  ---@param index integer
  ---@return boolean changed
  local function select(index)
    if index < 1 or index > #items or index == selected then return false end

    setTabState(children[selected], selected, false)
    selected = index
    setTabState(children[index], index, true)
    if onSelect then onSelect(index, items[index]) end
    return true
  end

  for index = 1, #items do
    local item = items[index]
    local itemIndex = index
    ---@return boolean
    local function activate()
      select(itemIndex)
      return true
    end

    local events = {}
    pointer.follow(
      events,
      ---@param state? 'hover'|'pressed'
      ---@return nil
      function(state)
        pointers[itemIndex] = state
        setTabState(children[itemIndex], itemIndex, itemIndex == selected)
        if onPointer then onPointer() end
      end
    )

    local label = itemLabel(item)
    if index == selected then label = StrFormat('%s%s%s', selectedPrefix, label, selectedSuffix) end

    children[index] = button {
      name = StrFormat('tab_%s', index),
      label = label,
      template = joined and CellTemplate or nil,
      -- The size is set once every cell is known. Having one is what centers the label.
      props = mergeInto({}, options.buttonProps, joined and { size = options.props.size } or nil),
      labelProps = mergeInto({}, options.labelProps),
      events = events,
      onActivate = activate,
    }

    local child = children[index]

    baseButtonProps[index] = mergeInto({}, child.props)
    baseLabelProps[index] = mergeInto({}, Assert(pointer.labelOf(child)).props)

    if index == selected then setTabState(child, index, true) end
  end

  local layout = joined and joinedBox(options, children)
    or row {
      name = options.name,
      props = options.props,
      external = options.external,
      events = options.events,
      userData = options.userData,
      children = children,
    }

  -- Left and Right change the tab. At either end they are not used, so focus can move on.
  intents.set(
    layout,
    ---@param intent H3UI.FocusIntent
    ---@return boolean?
    function(intent)
      if intent == 'right' then return select(selected + 1) end
      if intent == 'left' then return select(selected - 1) end
    end
  )

  intents.watch(
    layout,
    ---@param isFocused boolean
    ---@return nil
    function(isFocused)
      focused = isFocused
      if children[selected] then setTabState(children[selected], selected, true) end
    end
  )

  return layout
end

return tabs
