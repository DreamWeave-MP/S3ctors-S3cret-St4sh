---@omw-context menu|player

---How a button that is part of a larger component answers the pointer. Theme state rules reach only
---the component itself, so the component colors such a button on its own.
---@module 'scripts.h3.components.pointer'

local ui = require 'openmw.ui'

local appearance = require 'scripts.h3.ui.appearance'
local button = require 'scripts.h3.components.button'
local eventHandlers = require 'scripts.h3.components.eventHandlers'

local Assert, Next = assert, next

local UiType = ui.TYPE

---Follow the pointer over a widget.
---@param events table<string, function|openmw.async.Callback>
---@param changed fun(state?: 'hover'|'pressed') Told nil when the pointer leaves.
---@return nil
local function follow(events, changed)
  ---@type 'hover'|'pressed'|nil
  local current

  ---@param state? 'hover'|'pressed'
  ---@return nil
  local function set(state)
    if state == current then return end
    current = state
    changed(state)
  end

  eventHandlers.add(events, 'focusGain', function() set 'hover' end)
  eventHandlers.add(events, 'focusLoss', function() set() end)
  eventHandlers.add(
    events,
    'mousePress',
    ---@param event? openmw.ui.MouseEvent
    ---@return nil
    function(event)
      if event and event.button == 1 then set 'pressed' end
    end
  )
  eventHandlers.add(events, 'mouseRelease', function()
    if current then set 'hover' end
  end)
end

---The label inside a button, whatever is drawn around it.
---@param layout openmw.ui.LayoutOrElement
---@return openmw.ui.Layout?
local function labelOf(layout)
  if layout.type == UiType.Text then
    return layout --[[@as openmw.ui.Layout]]
  end

  local content = layout.content
  if not content then return end

  for index = 1, #content do
    local label = labelOf(content[index])
    if label then return label end
  end
end

---A text button whose label shows the pointer, as that of a button on its own does.
---@param options H3.ButtonOptions
---@param changed? fun() Told when the label has a new color, which needs a redraw.
---@return openmw.ui.Layout
local function textButton(options, changed)
  local events = {}
  if options.events then
    for name, callback in Next, options.events do
      events[name] = callback
    end
  end
  options.events = events

  local label, color
  follow(
    events,
    ---@param state? 'hover'|'pressed'
    ---@return nil
    function(state)
      label.props.textColor = state == 'pressed' and appearance.token 'color.textPressed'
        or state and appearance.token 'color.textHover'
        or color
      if changed then changed() end
    end
  )

  local layout = button(options)
  label = Assert(labelOf(layout), 'H3 text button requires a label')
  color = label.props.textColor

  return layout
end

return {
  follow = follow,
  labelOf = labelOf,
  textButton = textButton,
}
