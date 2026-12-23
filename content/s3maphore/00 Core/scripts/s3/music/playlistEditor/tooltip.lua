---@module 'doc.s3maphoreTypes'
---@omw-context player

---A few lines of help beside the pointer, while it rests on something.

local Interfaces = require 'openmw.interfaces'
local async = require 'openmw.async'
local openmwUi = require 'openmw.ui'
local util = require 'openmw.util'

local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local Assert, MathMax, MathMin = assert, math.max, math.min

local UiContent, UiCreate, UiLayers, UiType, UtilVector2 =
  openmwUi.content, openmwUi.create, openmwUi.layers, openmwUi.TYPE, util.vector2

-- The topmost layer takes no pointer events, so the tooltip never comes between the pointer and
-- what it explains.
local Layer = 'Notification'
local Below, Padding, TextWidth = 24, 8, 320
local FullSize = UtilVector2(1, 1)
local Backdrop = {
  resource = openmwUi.texture { path = 'white' },
  color = util.color.rgb(0, 0, 0),
  alpha = 0.9,
  relativeSize = FullSize,
}

local Tooltip = {}

---@type openmw.ui.Element?
local element
---@type string?
local shown

---@return nil
function Tooltip.hide()
  if element then element:destroy() end
  element, shown = nil, nil
end

---@return boolean
function Tooltip.isShown() return element ~= nil end

---Below the pointer, or above it where there is no room.
---@param pointer openmw.util.Vector2
---@param size openmw.util.Vector2
---@return openmw.util.Vector2
local function place(pointer, size)
  local index = UiLayers.indexOf(Layer)
  local layer = index and UiLayers[index]
  local screen = layer and layer.size or openmwUi.screenSize()

  local y = pointer.y + Below
  if y + size.y > screen.y then y = pointer.y - Padding - size.y end
  return UtilVector2(MathMax(0, MathMin(pointer.x, screen.x - size.x)), MathMax(0, y))
end

---@param text string
---@param pointer openmw.util.Vector2
---@return nil
function Tooltip.show(text, pointer)
  if element and shown == text then
    local props = element.layout.props
    props.position = place(pointer, props.size)
    element:update()
    return
  end

  Tooltip.hide()
  local ui = Assert(Interfaces.H3UI, 'S3maphore needs H3UI')
  local textSize = Widgets.textSize(ui)
  local textHeight = Widgets.lineCount(text, TextWidth, textSize) * textSize
  local size = UtilVector2(TextWidth + 2 * Padding, textHeight + 2 * Padding)

  shown = text
  element = UiCreate {
    type = UiType.Widget,
    layer = Layer,
    name = 'S3maphore_PlaylistEditor_Tooltip',
    props = { position = place(pointer, size), size = size },
    content = UiContent {
      { type = UiType.Image, props = Backdrop },
      ui.tooltip {
        props = { size = size },
        children = {
          ui.text {
            text = text,
            props = {
              autoSize = false,
              multiline = true,
              position = UtilVector2(Padding, Padding),
              size = UtilVector2(TextWidth, textHeight),
              wordWrap = true,
            },
          },
        },
      },
    },
  }
end

---The events that show a tooltip while the pointer is on a widget.
---@param text fun(): string
---@return table<string, openmw.async.Callback>
function Tooltip.events(text)
  return {
    mouseMove = async:callback(
      ---@param event openmw.ui.MouseEvent
      ---@return nil
      function(event) Tooltip.show(text(), event.position) end
    ),
    focusLoss = async:callback(Tooltip.hide),
  }
end

return Tooltip
