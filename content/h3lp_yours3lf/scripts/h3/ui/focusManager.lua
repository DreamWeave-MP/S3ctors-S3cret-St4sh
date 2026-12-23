---@omw-context menu|player

---Holds where focus is on each H3 UI surface and moves it.
---@module 'scripts.h3.ui.focusManager'

local focus = require 'scripts.h3.ui.focus'
local intents = require 'scripts.h3.components.intents'
local services = require 'scripts.h3.ui.services'

local Assert, SetMetatable, TableRemove, Type = assert, setmetatable, table.remove, type

local WeakValues = { __mode = 'v' }

local Directions = { up = true, down = true, left = true, right = true }
local Others = { activate = true, cancel = true, remove = true, use = true }

-- A row asked for may hold nothing that takes focus; this bounds how many rows a single move will
-- build while looking for one that does.
local RowSearchLimit = 64

---@param registry H3UI.Registry
---@return H3UI.FocusManager
local function new(registry)
  local manager = {}

  ---@param surface H3UI.FocusSurface
  ---@return H3UI.FocusEntry[]?
  local function entriesOf(surface)
    local root = surface.root()
    if not root then return end
    return focus.collect(root, registry)
  end

  ---@param surface H3UI.FocusSurface
  ---@param entry? H3UI.FocusEntry
  ---@param reveal? boolean Scroll the control into view. Only for a move the player or the
  ---application made: finding the control again after a redraw must not undo their scrolling.
  ---@return nil
  local function apply(surface, entry, reveal)
    local previous = surface.held.layout
    local layout = entry and entry.layout or nil

    if previous ~= layout then
      if previous then
        registry.setFocused(previous, false)
        if intents.notify(previous, false) then
          local record = registry.focusable(previous)
          if record and record.invalidate then record.invalidate() end
        end
      end
      surface.held.layout = layout
      if surface.onFocus then surface.onFocus(layout) end
      if entry and intents.notify(entry.layout, true) and entry.record.invalidate then
        entry.record.invalidate()
      end
    end

    if entry then
      surface.path = focus.pathOf(entry)
      -- Set even when the layout is the one already held: its scope may have rebuilt its look.
      registry.setFocused(entry.layout, true)

      -- Every scrolling container around the control, outermost first, shows the child that
      -- leads to it. The innermost is remembered for when its row scrolls out of what is built.
      local chain = entry.chain
      surface.row = nil
      for depth = 1, #chain do
        local step = chain[depth]
        if step.rows then
          if reveal then step.rows.ensure(step.index) end
          surface.row = { rows = step.rows, index = step.index, depth = depth }
        end
      end
    else
      surface.path = nil
      surface.row = nil
    end
  end

  ---Whether the remembered path still names a control exactly.
  ---@param entries H3UI.FocusEntry[]
  ---@param path (string|integer)[]
  ---@return H3UI.FocusEntry?
  local function exact(entries, path)
    for index = 1, #entries do
      local chain = entries[index].chain
      if #chain == #path then
        local same = true
        for depth = 1, #chain do
          if chain[depth].key ~= path[depth] then
            same = false
            break
          end
        end
        if same then return entries[index] end
      end
    end
  end

  ---The control that holds focus now. A held layout that is no longer on the surface is replaced
  ---by the control its remembered path names.
  ---@param surface H3UI.FocusSurface
  ---@param entries H3UI.FocusEntry[]
  ---@return integer? index
  local function current(surface, entries)
    local held = surface.held.layout
    if held then
      for index = 1, #entries do
        if entries[index].layout == held then return index end
      end
    end

    if not surface.path then return end

    local index = focus.resolve(entries, surface.path)
    apply(surface, index and entries[index] or nil)
    return index
  end

  ---The controls on a surface, for acting on focus. If the focused row was scrolled out of what
  ---its list has built, the list is scrolled back to it first, so the intent acts on the control
  ---that holds focus and not on a neighbour.
  ---@param surface H3UI.FocusSurface
  ---@return H3UI.FocusEntry[]?
  local function recall(surface)
    local row = surface.row
    if row and not surface.held.layout and row.index <= row.rows.count() then
      row.rows.ensure(row.index)
    end
    return entriesOf(surface)
  end

  ---@param surface H3UI.FocusSurface
  ---@param request H3UI.FocusRowRequest
  ---@param from H3UI.FocusStep[]
  ---@param axis 'horizontal'|'vertical'
  ---@return H3UI.FocusEntry?
  local function intoRow(surface, request, from, axis)
    local rows, wanted = request.rows, request.index
    local step = request.forward and 1 or -1

    for _ = 1, RowSearchLimit do
      if wanted < 1 or wanted > rows.count() then return end

      rows.ensure(wanted)

      local entries = entriesOf(surface)
      if not entries then return end

      local found = focus.under(entries, request.depth, request.container, wanted)
      if #found > 0 then
        return entries[focus.enter(entries, found, request.depth + 1, from, axis, request.forward)]
      end

      wanted = wanted + step
    end
  end

  ---@param surface H3UI.FocusSurface
  ---@param direction 'up'|'down'|'left'|'right'
  ---@return boolean moved
  function manager.navigate(surface, direction)
    Assert(Directions[direction], 'H3 UI focus direction must be up, down, left or right')

    local entries = recall(surface)
    if not entries or #entries == 0 then
      apply(surface, nil)
      return false
    end

    local index = current(surface, entries)
    if not index then
      -- Nothing held yet: the first move puts focus on the surface.
      local forward = direction == 'down' or direction == 'right'
      apply(surface, entries[forward and 1 or #entries], true)
      return true
    end

    local target, request = focus.move(entries, index, direction, registry)
    local entry = target and entries[target] or nil
    if request then
      local axis = (direction == 'up' or direction == 'down') and 'vertical' or 'horizontal'
      entry = intoRow(surface, request, entries[index].chain, axis)
    end
    if not entry then return false end

    apply(surface, entry, true)
    return true
  end

  ---Put focus on one control, or clear it with nil.
  ---@param surface H3UI.FocusSurface
  ---@param layout? openmw.ui.Layout
  ---@return boolean found
  function manager.focus(surface, layout)
    if not layout then
      apply(surface, nil)
      return true
    end

    local entries = entriesOf(surface)
    if not entries then return false end

    for index = 1, #entries do
      if entries[index].layout == layout then
        apply(surface, entries[index], true)
        return true
      end
    end

    return false
  end

  ---@param surface H3UI.FocusSurface
  ---@return openmw.ui.Layout?
  function manager.focused(surface)
    local entries = entriesOf(surface)
    if not entries then return end

    -- Reading must not move focus, so this does not fall back to the nearest survivor.
    local held = surface.held.layout
    for index = 1, #entries do
      if entries[index].layout == held then return held end
    end

    local entry = surface.path and exact(entries, surface.path)
    return entry and entry.layout or nil
  end

  ---Find the held control again after content changed. Rows and children are rebuilt as new
  ---layouts, which start without the focused look.
  ---@param surface H3UI.FocusSurface
  ---@return nil
  function manager.refresh(surface)
    if not surface.path then return end

    local entries = entriesOf(surface)
    if not entries then return end

    local held = surface.held.layout
    for position = 1, #entries do
      if entries[position].layout == held then return apply(surface, entries[position]) end
    end

    local entry = exact(entries, surface.path)
    if entry then return apply(surface, entry) end

    -- The row is still in its list but scrolled out of what is built. Focus has not gone
    -- anywhere: it shows again when the row is built, and the next move starts from the rows
    -- that are.
    local row = surface.row
    if row and row.index <= row.rows.count() then
      if held then registry.setFocused(held, false) end
      surface.held.layout = nil
      return
    end

    local index = focus.resolve(entries, surface.path)
    apply(surface, index and entries[index] or nil)
  end

  -- Open surfaces, oldest first. The last one receives intents.
  local stack = {}
  local touched = false

  ---Take the focused look off a surface without forgetting where focus was.
  ---@param surface H3UI.FocusSurface
  ---@return nil
  local function dim(surface)
    local held = surface.held.layout
    if not held then return end

    registry.setFocused(held, false)
    if intents.notify(held, false) then
      local record = registry.focusable(held)
      if record and record.invalidate then record.invalidate() end
    end
    surface.held.layout = nil
  end

  ---The surface that receives intents: the one opened last that still has an Element.
  ---@return H3UI.FocusSurface?
  function manager.top()
    for index = #stack, 1, -1 do
      if stack[index].root() then return stack[index] end
    end
  end

  ---@param surface H3UI.FocusSurface
  ---@return integer?
  local function position(surface)
    for index = 1, #stack do
      if stack[index] == surface then return index end
    end
  end

  ---Put a surface on top. The one it covers keeps its place but stops showing focus.
  ---@param surface H3UI.FocusSurface
  ---@return nil
  function manager.open(surface)
    local previous = manager.top()
    if previous == surface then return end

    local index = position(surface)
    if index then TableRemove(stack, index) end
    stack[#stack + 1] = surface

    if previous then dim(previous) end
    manager.refresh(surface)
  end

  ---Take a surface out, wherever it sits. If it was on top, the one beneath shows focus again
  ---where it had it.
  ---@param surface H3UI.FocusSurface
  ---@return nil
  function manager.close(surface)
    local index = position(surface)
    if not index then return end

    local drag = services.drag
    if drag then drag.cancel() end

    local wasTop = manager.top() == surface
    TableRemove(stack, index)
    dim(surface)

    local top = manager.top()
    if wasTop and top then manager.refresh(top) end
  end

  ---@param surface H3UI.FocusSurface
  ---@return boolean
  function manager.isOpen(surface) return position(surface) ~= nil end

  ---Deliver an intent to the surface on top.
  ---@param intent H3UI.FocusIntent
  ---@return boolean handled
  function manager.deliver(intent)
    local top = manager.top()
    if not top then return false end
    return manager.intent(top, intent)
  end

  ---Offer a press of a key or button to the surface on top, before it becomes an intent.
  ---@param device H3UI.InputBindingDevice
  ---@param button integer
  ---@return boolean taken
  function manager.press(device, button)
    local top = manager.top()
    return top ~= nil and top.onPress ~= nil and top.onPress(device, button) == true
  end

  ---Note that some scope redrew, so held focus may sit on a layout that was replaced.
  ---@return nil
  function manager.touch() touched = true end

  ---Once a frame: find held controls again if anything redrew since the last one.
  ---@return nil
  function manager.flush()
    if not touched then return end
    touched = false

    local top = manager.top()
    if top then manager.refresh(top) end
  end

  ---Deliver one intent to a surface.
  ---@param surface H3UI.FocusSurface
  ---@param intent H3UI.FocusIntent
  ---@return boolean handled
  function manager.intent(surface, intent)
    Assert(
      Directions[intent] or Others[intent],
      'H3 UI intent must be up, down, left, right, activate, cancel, use or remove'
    )

    local entries = recall(surface)
    local entry
    if entries then
      local index = current(surface, entries)
      entry = index and entries[index] or nil
    end

    -- An item being dragged or carried is put back before Cancel means anything else,
    -- wherever focus is.
    if intent == 'cancel' then
      local drag = services.drag
      if drag and drag.cancel() then return true end
    end

    -- The focused control is offered every intent first: a slider uses Left and Right itself.
    if entry and Directions[intent] then
      local handler = intents.get(entry.layout)
      if handler and handler(intent, entry.layout) == true then
        if entry.record.invalidate then entry.record.invalidate() end
        return true
      end
    end

    if Directions[intent] then
      ---@cast intent 'up'|'down'|'left'|'right'
      return manager.navigate(surface, intent)
    end

    if entry then
      local layout = entry.layout
      local handler = intents.get(layout)
      if handler and handler(intent, layout) == true then
        if entry.record.invalidate then entry.record.invalidate() end
        return true
      end

      if intent == 'activate' then
        -- What a click on the control would do. There is no pointer, so no event either.
        local click = layout.events and layout.events.mouseClick
        if not click then return false end

        click(nil, layout)
        if entry.record.invalidate then entry.record.invalidate() end
        return true
      end
    end

    if intent == 'cancel' and surface.onCancel then
      surface.onCancel()
      return true
    end
    if (intent == 'use' or intent == 'remove') and surface.onIntent then
      ---@cast intent 'use'|'remove'
      return surface.onIntent(intent) == true
    end

    return false
  end

  ---@param root fun(): openmw.ui.Layout?
  ---@param onCancel? fun(): nil
  ---@param onIntent? fun(intent: 'use'|'remove'): boolean?
  ---@param onPress? fun(device: H3UI.InputBindingDevice, button: integer): boolean?
  ---@param onFocus? fun(layout?: openmw.ui.Layout)
  ---@return H3UI.FocusSurface
  function manager.surface(root, onCancel, onIntent, onPress, onFocus)
    Assert(Type(root) == 'function', 'H3 UI focus surface requires a root function')
    Assert(
      onCancel == nil or Type(onCancel) == 'function',
      'H3 UI surface onCancel must be a function'
    )
    Assert(
      onIntent == nil or Type(onIntent) == 'function',
      'H3 UI surface onIntent must be a function'
    )
    Assert(
      onPress == nil or Type(onPress) == 'function',
      'H3 UI surface onPress must be a function'
    )
    Assert(
      onFocus == nil or Type(onFocus) == 'function',
      'H3 UI surface onFocus must be a function'
    )
    return {
      root = root,
      onCancel = onCancel,
      onIntent = onIntent,
      onPress = onPress,
      onFocus = onFocus,
      held = SetMetatable({}, WeakValues),
    }
  end

  return manager
end

return new
