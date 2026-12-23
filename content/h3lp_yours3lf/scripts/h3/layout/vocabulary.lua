---@omw-context none

---What a resolved layout may say: the engine's widget types, and the properties, external values and
---events it reads for each. From `allUsedProperties` and `propagateEvent` in the engine's
---`components/lua_ui`; the format is described in docs/concepts/resolved-layout.md.
---@module 'scripts.h3.layout.vocabulary'

local Next = next

---@type table<string, H3UI.LayoutValueKind>
local Common = {
  alpha = 'number',
  anchor = 'vector2',
  ignorePointerEvents = 'boolean',
  inheritAlpha = 'boolean',
  padding = 'vector4',
  pointer = 'string',
  position = 'vector2',
  propagateEvents = 'boolean',
  relativePosition = 'vector2',
  relativeSize = 'vector2',
  size = 'vector2',
  visible = 'boolean',
}

---@type table<string, table<string, H3UI.LayoutValueKind>>
local Props = {
  Widget = {},
  Container = {},
  Flex = {
    align = 'alignment',
    arrange = 'alignment',
    autoSize = 'boolean',
    gap = 'number',
    horizontal = 'boolean',
    wrap = 'boolean',
  },
  Image = { color = 'color', resource = 'texture', tileH = 'boolean', tileV = 'boolean' },
  Text = {
    autoSize = 'boolean',
    multiline = 'boolean',
    readOnly = 'boolean',
    text = 'string',
    textAlignH = 'alignment',
    textAlignV = 'alignment',
    textColor = 'color',
    textShadow = 'boolean',
    textShadowColor = 'color',
    textSize = 'number',
    wordWrap = 'boolean',
  },
  TextEdit = {
    autoSize = 'boolean',
    multiline = 'boolean',
    readOnly = 'boolean',
    text = 'string',
    textAlignH = 'alignment',
    textAlignV = 'alignment',
    textColor = 'color',
    textSize = 'number',
    wordWrap = 'boolean',
  },
}

for _, props in Next, Props do
  for name, kind in Next, Common do
    props[name] = kind
  end
end

local Events = {
  focusGain = true,
  focusLoss = true,
  keyPress = true,
  keyRelease = true,
  mouseClick = true,
  mouseDoubleClick = true,
  mouseMove = true,
  mousePress = true,
  mouseRelease = true,
  mouseWheel = true,
  textInput = true,
}

---@param widgetType string
---@param event string
---@return boolean
local function hears(widgetType, event)
  return Events[event] == true or event == 'textChanged' and widgetType == 'TextEdit'
end

return {
  VERSION = 1,
  alignments = { 'Start', 'Center', 'End' },
  external = { grow = 'number', slot = 'boolean', stretch = 'number' },
  hears = hears,
  props = Props,
}
