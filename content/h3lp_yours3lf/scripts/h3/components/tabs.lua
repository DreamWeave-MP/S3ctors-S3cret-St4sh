---@omw-context menu|player

local appearance = require 'scripts.h3.ui.appearance'
local button = require 'scripts.h3.components.button'
local intents = require 'scripts.h3.components.intents'
local row = require 'scripts.h3.components.row'

local MathFloor, MathMax, MathMin, Next, StrFormat, Type =
  math.floor, math.max, math.min, next, string.format, type

local EmptyOptions, EmptyItems = {}, {}

---@param layout openmw.ui.Layout
---@return openmw.ui.Layout
local function labelLayout(layout)
  ---@type openmw.ui.Layout
  local result = layout.content[1]

  while result.content do
    result = result.content[1]
  end

  return result
end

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

---@param options? H3.TabsOptions
---@return openmw.ui.Layout
local function tabs(options)
  options = options or EmptyOptions

  local items = options.items or EmptyItems
  local selected = MathFloor(options.selected or 1)
  selected = MathMax(1, MathMin(selected, MathMax(#items, 1)))

  local selectedPrefix = options.selectedPrefix or '[ '
  local selectedSuffix = options.selectedSuffix or ' ]'
  local onSelect = options.onSelect
  local children = {}
  local baseButtonProps = {}
  local baseLabelProps = {}
  local focused = false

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

    local labelTextLayout = labelLayout(layout)
    applyOverrides(layout.props, baseButtonProps[index], options.selectedProps, isSelected)
    applyOverrides(
      labelTextLayout.props,
      baseLabelProps[index],
      options.selectedLabelProps,
      isSelected
    )

    labelTextLayout.props.text = label

    -- The selected tab shows focus. A theme rule cannot: this function rewrites the same colour
    -- whenever the selection changes.
    local selectedLabelProps = options.selectedLabelProps
    local color = baseLabelProps[index].textColor
    if isSelected and focused then
      color = appearance.token 'color.textPressed'
    elseif isSelected and selectedLabelProps and selectedLabelProps.textColor ~= nil then
      color = selectedLabelProps.textColor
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

    local label = itemLabel(item)
    if index == selected then label = StrFormat('%s%s%s', selectedPrefix, label, selectedSuffix) end

    children[index] = button {
      name = StrFormat('tab_%s', index),
      label = label,
      props = mergeInto({}, options.buttonProps),
      labelProps = mergeInto({}, options.labelProps),
      onActivate = activate,
    }

    local child = children[index]

    baseButtonProps[index] = mergeInto({}, child.props)
    baseLabelProps[index] = mergeInto({}, labelLayout(child).props)

    if index == selected then setTabState(child, index, true) end
  end

  local layout = row {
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
