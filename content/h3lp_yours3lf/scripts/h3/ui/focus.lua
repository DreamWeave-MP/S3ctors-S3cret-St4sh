---@omw-context menu|player

---Focus order for H3 UI surfaces. Lua cannot read where the engine placed a widget, so order and
---direction come from the layouts H3 generated: declaration order, and the rows and columns that
---hold each control.
---@module 'scripts.h3.ui.focus'

local ui = require 'openmw.ui'

local MathAbs, Type = math.abs, type

local FlexType = ui.TYPE.Flex

---@param layout openmw.ui.Layout
---@return 'horizontal'|'vertical'|'none'
local function axisOf(layout)
  if layout.type ~= FlexType then return 'none' end
  if layout.props and layout.props.horizontal then return 'horizontal' end
  return 'vertical'
end

---The direction a container lays its children along. A scroll container says which way it
---scrolls, since its children are placed by hand and carry no direction themselves.
---@param step H3UI.FocusStep
---@return 'horizontal'|'vertical'|'none'
local function stepAxis(step)
  local rows = step.rows
  if rows and rows.axis then return rows.axis end
  return axisOf(step.container)
end

---Every control under a root that can take focus, in layout order, each with the containers that
---hold it from the root down. A control is one stop: its own children are not searched. A nested
---Element is searched through its layout, and a hidden layout is skipped with all it holds.
---@param root openmw.ui.Layout
---@param registry H3UI.Registry
---@return H3UI.FocusEntry[]
local function collect(root, registry)
  local entries = {}
  -- Bodies of scrolling collections met on this walk, each with its rows.
  local bodies = {}

  ---@param layout openmw.ui.Layout
  ---@param chain H3UI.FocusStep[]
  ---@return nil
  local function visit(layout, chain)
    local props = layout.props
    if props and props.visible == false then return end

    local content = layout.content
    local record = registry.focusable(layout)
    if record then
      local at = record.at
      if not (at and content) then
        entries[#entries + 1] = { layout = layout, record = record, chain = chain }
        return
      end

      -- The control holds other controls, so it takes the place of one of its own children and
      -- the rest are searched as usual.
      local ownChain = {}
      for depth = 1, #chain do
        ownChain[depth] = chain[depth]
      end
      ownChain[#ownChain + 1] = { container = layout, index = content:indexOf(at) or 1, key = at }
      entries[#entries + 1] = { layout = layout, record = record, chain = ownChain }
    end

    if not content then return end

    local body, bodyRows = registry.rows(layout)
    if body then bodies[body] = bodyRows end

    local virtual = bodies[layout]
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

---The keys that name a control's place: its own and its containers', from the root down. Focus is
---remembered by these and not by the layout, because layouts are replaced whenever content is.
---@param entry H3UI.FocusEntry
---@return (string|integer)[]
local function pathOf(entry)
  local path = {}
  for depth = 1, #entry.chain do
    path[depth] = entry.chain[depth].key
  end
  return path
end

---The control a remembered path names now. When the control is gone this is the nearest survivor:
---the one that shares the most of the path, and among those the one closest by index where the
---paths part.
---@param entries H3UI.FocusEntry[]
---@param path (string|integer)[]
---@return integer? index
local function resolve(entries, path)
  local best, bestShared, bestDistance

  for index = 1, #entries do
    local chain = entries[index].chain
    local shared = 0
    while shared < #chain and shared < #path and chain[shared + 1].key == path[shared + 1] do
      shared = shared + 1
    end

    local distance = 0
    local theirs, ours = chain[shared + 1], path[shared + 1]
    if theirs and Type(theirs.index) == 'number' and Type(ours) == 'number' then
      distance = MathAbs(theirs.index - ours)
    end

    if not best or shared > bestShared or (shared == bestShared and distance < bestDistance) then
      best, bestShared, bestDistance = index, shared, distance
    end
  end

  return best
end

---Pick where focus lands inside a container it has just moved into.
---Along the direction of travel it takes the near end: the first control going forward, the last
---going back. Across it, as when moving down into a row, it keeps the place it had in the row it
---left, which is what makes a column of rows behave as a grid.
---@param entries H3UI.FocusEntry[]
---@param candidates integer[] Indexes into entries, all under one container at this depth.
---@param depth integer
---@param from H3UI.FocusStep[] The chain of the control focus is leaving.
---@param axis 'horizontal'|'vertical'
---@param forward boolean
---@return integer index
local function enter(entries, candidates, depth, from, axis, forward)
  while #candidates > 1 do
    local step = entries[candidates[1]].chain[depth]
    if not step then break end

    local containerAxis = stepAxis(step)
    local cross
    if containerAxis ~= axis and containerAxis ~= 'none' then
      local left = from[depth]
      cross = left and stepAxis(left) == containerAxis and left.index or 1
    end

    local chosen
    for position = 1, #candidates do
      local index = entries[candidates[position]].chain[depth].index
      if not chosen then
        chosen = index
      elseif cross then
        if MathAbs(index - cross) < MathAbs(chosen - cross) then chosen = index end
      elseif forward then
        if index < chosen then chosen = index end
      elseif index > chosen then
        chosen = index
      end
    end

    local narrowed = {}
    for position = 1, #candidates do
      local candidate = candidates[position]
      if entries[candidate].chain[depth].index == chosen then
        narrowed[#narrowed + 1] = candidate
      end
    end

    candidates, depth = narrowed, depth + 1
  end

  return candidates[forward and 1 or #candidates]
end

---Every control under one child of a container.
---@param entries H3UI.FocusEntry[]
---@param depth integer
---@param container openmw.ui.Layout
---@param childIndex integer
---@return integer[]
local function under(entries, depth, container, childIndex)
  local found = {}
  for index = 1, #entries do
    local step = entries[index].chain[depth]
    if step and step.container == container and step.index == childIndex then
      found[#found + 1] = index
    end
  end
  return found
end

---Where a move in one direction takes focus.
---Up and Down move along a column, Left and Right along a row. A move that a container cannot
---make is passed to the container around it, so focus leaves a row sideways into whatever sits
---beside the row. Hand-positioned children have no direction: any move steps through them in
---declaration order. Focus stops at the edge unless the container asked for it to wrap.
---A list that builds its rows on demand may hold no layout yet for the row wanted; then the second
---result names that row, for the caller to have built and try again.
---@param entries H3UI.FocusEntry[]
---@param current integer
---@param direction 'up'|'down'|'left'|'right'
---@param registry H3UI.Registry
---@return integer? target
---@return H3UI.FocusRowRequest? request
local function move(entries, current, direction, registry)
  local axis = (direction == 'up' or direction == 'down') and 'vertical' or 'horizontal'
  local forward = direction == 'down' or direction == 'right'
  local chain = entries[current].chain

  for depth = #chain, 1, -1 do
    local step = chain[depth]
    local container = step.container
    local containerAxis = stepAxis(step)

    if containerAxis == axis or containerAxis == 'none' then
      local nearest, lowest, highest
      for index = 1, #entries do
        local other = entries[index].chain[depth]
        if other and other.container == container then
          local otherIndex = other.index
          if not lowest or otherIndex < lowest then lowest = otherIndex end
          if not highest or otherIndex > highest then highest = otherIndex end

          if forward then
            if otherIndex > step.index and (not nearest or otherIndex < nearest) then
              nearest = otherIndex
            end
          elseif otherIndex < step.index and (not nearest or otherIndex > nearest) then
            nearest = otherIndex
          end
        end
      end

      local rows = step.rows
      if rows then
        local wanted = step.index + (forward and 1 or -1)
        local count = rows.count()
        if (wanted < 1 or wanted > count) and registry.wrapsFocus(container) and count > 1 then
          wanted = forward and 1 or count
        end
        if wanted >= 1 and wanted <= count and wanted ~= nearest then
          return nil,
            { rows = rows, container = container, depth = depth, index = wanted, forward = forward }
        end
      elseif not nearest and registry.wrapsFocus(container) then
        nearest = forward and lowest or highest
        if nearest == step.index then nearest = nil end
      end

      if nearest then
        return enter(
          entries,
          under(entries, depth, container, nearest),
          depth + 1,
          chain,
          axis,
          forward
        )
      end
    end
  end
end

return {
  axisOf = axisOf,
  collect = collect,
  enter = enter,
  move = move,
  pathOf = pathOf,
  resolve = resolve,
  under = under,
}
