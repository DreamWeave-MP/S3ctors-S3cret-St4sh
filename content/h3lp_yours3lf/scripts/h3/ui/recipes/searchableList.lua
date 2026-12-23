---@omw-context menu|player

local ui = require 'openmw.ui'

local activation = require 'scripts.h3.ui.recipes.activation'
local scrollBody = require 'scripts.h3.components.scrollBody'

local Assert, Next, RawGet, StrFind, StrFormat, StrLower, ToString, Type =
  assert, next, rawget, string.find, string.format, string.lower, tostring, type

local UiCreate = ui.create

---@param ctx H3UI.RecipeContext
---@param item H3UI.SearchableListItem
---@param index integer
---@param activate? H3UI.ActivationState
---@return openmw.ui.Layout
local function listItem(ctx, item, index, activate)
  if Type(item) == 'string' or Type(item) == 'number' then
    local layout = ctx.listItem {
      role = 'item',
      label = ToString(item),
      name = StrFormat('item_%s', ToString(index)),
    }
    return activation.bind(activate, layout, item, index)
  end

  Assert(
    Type(item) == 'table',
    'H3 UI searchableList item must be text, number, descriptor, or layout'
  )

  Assert(
    not RawGet(item, 'component') and not RawGet(item, 'recipe'),
    'H3 UI searchableList items must be descriptors or constructed layouts'
  )

  if item.type then
    ---@cast item openmw.ui.Layout
    return activation.bind(activate, item, item, index, true)
  end

  ---@cast item H3UI.ListItemOptions
  local spec = { name = item.name or StrFormat('item_%s', ToString(index)) }
  for key, value in Next, item do
    if key ~= 'name' then spec[key] = value end
  end
  spec.role = spec.role or 'item'

  return activation.bind(activate, ctx.listItem(spec), item, index)
end

---@param item H3UI.SearchableListItem
---@param index integer
---@param text? fun(item: H3UI.SearchableListItem, index: integer): string
---@return string
local function itemText(item, index, text)
  if text then return ToString(text(item, index) or '') end
  if Type(item) == 'string' or Type(item) == 'number' then return ToString(item) end
  if Type(item) ~= 'table' then return '' end

  return ToString(item.label or item.name or '')
end

---@param ctx H3UI.RecipeContext
---@param spec H3UI.SearchableListOptions
---@return openmw.ui.Layout
local function searchableList(ctx, spec)
  Assert(ctx._isChildScope, 'H3 UI searchableList requires a child scope; call scope.child()')

  local items = spec.items or {}
  local activate = activation.new(spec.onActivate)
  local query = spec.query or ''

  Assert(Type(query) == 'string', 'H3 UI searchableList query must be a string')
  Assert(
    spec.text == nil or Type(spec.text) == 'function',
    'H3 UI searchableList text must be a function'
  )

  local searchText = {}
  for index = 1, #items do
    local item = items[index]
    searchText[index] = StrLower(itemText(item, index, spec.text))
  end

  local resultsElement
  local resultsUi = ctx.child {
    ---@return openmw.ui.Element?
    element = function() return resultsElement end,
    _ownsElement = true,
  }

  -- With windowed, a query yields the indexes that match and the list builds a row when it comes
  -- into view; otherwise it yields the rows themselves.
  local windowed = spec.scroll and spec.windowed
  local matches = {}

  ---@param filter string
  ---@return openmw.ui.Layout[]
  local function matchingEntries(filter)
    local entries, normalizedQuery = {}, StrLower(filter)
    matches = {}

    for index = 1, #items do
      if normalizedQuery == '' or StrFind(searchText[index], normalizedQuery, 1, true) then
        if windowed then
          matches[#matches + 1] = index
        else
          entries[#entries + 1] = listItem(resultsUi, items[index], index, activate)
        end
      end
    end

    return entries
  end

  ---@param position integer
  ---@return openmw.ui.Layout
  local function renderMatch(position)
    local index = matches[position]
    return listItem(resultsUi, items[index], index, activate)
  end

  local resultsLayout
  ---@param value string
  ---@param layout openmw.ui.Layout
  ---@return nil
  local function applyQuery(value, layout)
    if spec.onQueryChange then spec.onQueryChange(value, layout) end

    if not spec.scroll then
      resultsUi.setChildren(resultsLayout, matchingEntries(value))
      return
    end

    -- Back to the top while the rows are still those of the last query: moving builds rows.
    local scroller = resultsUi.scroller(resultsLayout)
    scroller.scrollTo(0)
    local entries = matchingEntries(value)
    if windowed then
      scroller.setItemCount(#matches)
    else
      scroller.setItems(entries)
    end
  end

  ---@type openmw.ui.LayoutOrElement[]
  local children = {
    ctx.searchInput {
      role = 'search',
      style = spec.searchStyle,
      value = query,
      onChange = applyQuery,
      clearable = spec.clearable,
      clearLabel = spec.clearLabel,
      props = spec.searchProps,
      inputProps = spec.inputProps,
    },
  }

  -- The list counts the rows it shows, which a query makes fewer than the items.
  local itemHeight = spec.itemHeight
  if Type(itemHeight) == 'function' then
    Assert(windowed, 'H3 UI searchableList takes a height for each item only with windowed')
    ---@cast itemHeight fun(index: integer): number
    local heightOf = itemHeight
    ---@param position integer
    ---@return number
    itemHeight = function(position) return heightOf(matches[position]) end
  end

  local initialEntries = matchingEntries(query)
  resultsLayout = resultsUi.list {
    role = 'results',
    style = spec.listStyle,
    items = initialEntries,
    props = spec.listProps,
    scroll = spec.scroll,
    itemHeight = itemHeight,
    step = spec.step,
    overscan = spec.overscan,
    offset = spec.offset,
    onScroll = spec.onScroll,
    itemCount = windowed and #matches or nil,
    renderItem = windowed and renderMatch or nil,
  }

  resultsElement = UiCreate(resultsLayout)
  children[#children + 1] = resultsElement

  local root = ctx.column {
    role = 'root',
    variant = spec.variant,
    tone = spec.tone,
    class = spec.class,
    classes = spec.classes,
    style = spec.style,
    name = spec.name,
    props = spec.props,
    external = spec.external,
    events = spec.events,
    userData = spec.userData,
    template = spec.template,
    gap = spec.gap or ctx.token 'spacing.sm',
    children = children,
  }
  if spec.scroll then scrollBody.share(root, resultsLayout) end
  return root
end

return searchableList
