---@omw-context menu|player

---Dragging an item slot's contents to another slot. H3UI says which slot the drag left and which
---one took it; the application moves the item.
---@module 'scripts.h3.components.drag'

local async = require 'openmw.async'
local input = require 'openmw.input'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local image = require 'scripts.h3.components.image'
local intents = require 'scripts.h3.components.intents'
local services = require 'scripts.h3.ui.services'

local SetMetatable, Type = setmetatable, type

local IsMouseButtonPressed, UiCreate, UtilVector2 =
  input.isMouseButtonPressed, ui.create, util.vector2

local LeftButton = 1

-- The pointer must travel this far with the button down before a press becomes a drag, so a
-- click with an unsteady hand still activates the slot.
local StartDistance = 4

-- The topmost layer that takes no pointer events: the icon is over every window and never
-- comes between the pointer and the slot under it.
local IconLayer = 'Notification'
local IconSize = UtilVector2(32, 32)
local IconAnchor = UtilVector2(0.5, 0.5)
local IconAlpha = 0.85

-- Where the icon waits while an item is carried by intent. Lua cannot read where a slot is on
-- screen, so the icon cannot ride on the focused one; it sits at the foot of the screen.
local CarriedAnchor = UtilVector2(0.5, 1)
local CarriedOffset = UtilVector2(0, -48)

---What each slot that drags or takes drops was built with. Weak, so a slot that leaves the
---screen leaves here too; nothing in a record reaches the layout it is filed under.
---@type table<openmw.ui.Layout, H3UI.DragRecord>
local Slots = SetMetatable({}, { __mode = 'k' })

---A left press on a draggable slot that has not travelled far enough yet.
---@type H3UI.DragPress?
local pressed

---The drag in progress. One at a time: there is one pointer.
---@type H3UI.DragState?
local active

---@param state H3UI.DragState
---@param position? openmw.util.Vector2 Where the pointer is. Without one the item is carried.
---@return nil
local function showIcon(state, position)
  local resource = state.record.resource
  if not resource then return end

  local props = { alpha = IconAlpha, size = state.record.iconSize or IconSize }
  if position then
    props.anchor = IconAnchor
    props.position = position
  else
    props.anchor = CarriedAnchor
    props.relativePosition = CarriedAnchor
    props.position = CarriedOffset
  end

  state.icon = UiCreate(image { resource = resource, props = props })
  state.icon.layout.layer = IconLayer
end

---End the drag. `target` is the slot that took the drop, or nil when nothing did.
---@param target? H3UI.DragRecord
---@return nil
local function finish(target)
  local state = active
  if not state then return end

  active = nil
  if state.icon then state.icon:destroy() end

  local record = state.record
  if record.onDragEnd then record.onDragEnd(record.slot, target and target.slot or nil) end
end

---@param target H3UI.DragRecord
---@param source H3UI.DragRecord
---@return boolean
local function accepts(target, source)
  if not target.onDrop then return false end

  local rule = target.acceptsDrop
  if rule == nil then return true end
  if Type(rule) == 'function' then return rule(source.slot, target.slot) == true end
  return rule == true
end

---The pointer was let go over `layout`.
---@param layout openmw.ui.Layout
---@return nil
local function dropOn(layout)
  local state = active
  if not state then return end

  local target = Slots[layout]
  if layout == state.layout or not target or not accepts(target, state.record) then
    finish(nil)
    return
  end

  target.onDrop(state.record.slot, target.slot)
  finish(target)
end

---@param layout openmw.ui.Layout
---@param record H3UI.DragRecord
---@param position? openmw.util.Vector2 Where the pointer is. Without one the item is carried.
---@return boolean began
local function begin(layout, record, position)
  pressed = nil
  if record.onDragStart and record.onDragStart(record.slot) == false then return false end

  active = { layout = layout, record = record, dropping = false, carried = position == nil }
  showIcon(active, position)
  return true
end

---@param event openmw.ui.MouseEvent
---@param layout openmw.ui.Layout
---@return nil
local function onMousePress(event, layout)
  if event.button ~= LeftButton then return end

  -- Only draggable slots listen for a press.
  local record = Slots[layout]
  if record then pressed = { layout = layout, record = record, position = event.position } end
end

---While the button is down the engine sends every pointer move to the slot that was pressed,
---wherever the pointer is. That is what lets the icon follow it across the screen.
---@param event openmw.ui.MouseEvent
---@param layout openmw.ui.Layout
---@return nil
local function onMouseMove(event, layout)
  local state = active
  if state then
    if state.dropping then
      dropOn(layout)
    elseif state.layout == layout and state.icon then
      state.icon.layout.props.position = event.position
      state.icon:update()
    end
    return
  end

  local press = pressed
  if not press or press.layout ~= layout then return end

  local travelled = event.position - press.position
  if travelled:length() >= StartDistance then begin(press.layout, press.record, event.position) end
end

---Letting go does not say what is under the pointer. The engine answers that next: it gives
---the pointer to the widget under it at once, and that slot's own handler takes the drop.
---@param event openmw.ui.MouseEvent
---@param layout openmw.ui.Layout
---@return nil
local function onMouseRelease(event, layout)
  if event.button ~= LeftButton then return end

  if pressed and pressed.layout == layout then pressed = nil end

  local state = active
  if state and state.layout == layout and not state.carried then state.dropping = true end
end

---@param _ nil
---@param layout openmw.ui.Layout
---@return nil
local function onFocusGain(_, layout)
  if active and active.dropping then dropOn(layout) end
end

local Handlers = {
  focusGain = onFocusGain,
  mouseMove = onMouseMove,
  mousePress = onMousePress,
  mouseRelease = onMouseRelease,
}

-- One callback for each event, shared by every slot. A grid has hundreds of slots.
local Shared = {}
for name, handler in next, Handlers do
  Shared[name] = async:callback(handler)
end

---@param events table<string, function|openmw.async.Callback>
---@param name string
---@return nil
local function listen(events, name)
  local previous = events[name]
  if not previous then
    events[name] = Shared[name]
    return
  end

  local handler = Handlers[name]
  events[name] = async:callback(
    ---@param event openmw.ui.MouseEvent
    ---@param layout openmw.ui.Layout
    ---@return boolean?
    function(event, layout)
      handler(event, layout)
      return previous(event, layout)
    end
  )
end

---Carrying by intent. Activate on a draggable slot picks its contents up, Activate on another
---slot places them there, and Activate on the slot they came from puts them back. A slot that
---is neither draggable nor carried to leaves Activate to its `onActivate`.
---@param intent H3UI.FocusIntent
---@param layout openmw.ui.Layout
---@return boolean? used
local function onIntent(intent, layout)
  if intent ~= 'activate' then return end

  local state = active
  if state then
    -- The pointer is dragging. One item moves at a time, and the slot is not activated either.
    if state.carried then dropOn(layout) end
    return true
  end

  local record = Slots[layout]
  if not record or not record.draggable then return end

  begin(layout, record, nil)
  return true
end

---Whether a slot built with these options drags or takes drops.
---@param options H3.ItemSlotOptions
---@return boolean
local function wanted(options) return options.draggable == true or options.onDrop ~= nil end

---Add what a slot needs to its events. Returns the table to use, which is a new one when the
---slot had no events of its own.
---@param events? table<string, function|openmw.async.Callback>
---@param options H3.ItemSlotOptions
---@return table<string, function|openmw.async.Callback>
local function attach(events, options)
  events = events or {}

  if options.draggable == true then
    listen(events, 'mousePress')
    listen(events, 'mouseRelease')
  end
  listen(events, 'mouseMove')
  if options.onDrop then listen(events, 'focusGain') end

  return events
end

---File a built slot under its layout.
---@param layout openmw.ui.Layout
---@param options H3.ItemSlotOptions
---@return nil
local function register(layout, options)
  intents.set(layout, onIntent)
  Slots[layout] = {
    acceptsDrop = options.acceptsDrop,
    draggable = options.draggable == true,
    iconSize = options.iconProps and options.iconProps.size or nil,
    onDragEnd = options.onDragEnd,
    onDragStart = options.onDragStart,
    onDrop = options.onDrop,
    resource = options.resource,
    slot = { name = options.name, userData = options.userData },
  }
end

---Whether a click on this slot is the end of a drag that came back to where it started. The
---engine reports letting go over the pressed slot as a click, and that one is not an activation.
---@param layout openmw.ui.Layout
---@return boolean
local function endsHere(layout) return active ~= nil and active.dropping and active.layout == layout end

---Whether a drag is in progress.
---@return boolean
local function isActive() return active ~= nil end

---Abandon the drag in progress. The source's `onDragEnd` runs with no target.
---@return boolean cancelled Whether there was one.
local function cancel()
  pressed = nil
  if not active then return false end

  finish(nil)
  return true
end

---Cancel puts a carried item back wherever focus is, and so does closing a surface: the window
---the item was to be placed in may be the one that closed.
services.carry = {
  ---@return boolean
  cancel = function()
    if not active or not active.carried then return false end
    return cancel()
  end,
}

---Called once a frame. A drop that no slot took has ended over the source, over a slot that
---takes none, or over no slot at all. A drag whose button is no longer down lost its release,
---as when its window closed under the pointer.
---@return nil
local function flush()
  local state = active
  if not state then
    if pressed and not IsMouseButtonPressed(LeftButton) then pressed = nil end
    return
  end

  if state.carried then return end
  if state.dropping or not IsMouseButtonPressed(LeftButton) then finish(nil) end
end

return {
  attach = attach,
  cancel = cancel,
  endsHere = endsHere,
  flush = flush,
  isActive = isActive,
  register = register,
  wanted = wanted,
}
