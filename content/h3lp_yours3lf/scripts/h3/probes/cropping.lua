---@omw-context player

local I = require 'openmw.interfaces'
local async = require 'openmw.async'
local input = require 'openmw.input'
local openmwDebug = require 'openmw.debug'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local textures = require 'scripts.h3.ui.textures'

local Print, StrFormat, StrRep = print, string.format, string.rep

local ColorRgb, InsertKey, UiContent, UiCreate, UiType, Vector2 =
  util.color.rgb, input.KEY.Insert, ui.content, ui.create, ui.TYPE, util.vector2

local Prefix = '[H3UI crop probe]'
local InterfaceMode = 'Interface'
local NoWindows = { windows = {} }

local ViewportSize, ChildOffset, ChildSize, FrameWidth = 120, -40, 200, 2
local CaseSpacing, FirstCaseX, CaseY, LabelY, LegendY = 185, 60, 90, 20, 270
local RootPosition, RootSize = Vector2(80, 80), Vector2(800, 330)
local RowCount = 5
local RowHeight = ChildSize / RowCount
local ScreenshotDelayFrames = 10

local White = textures.create { path = 'white' }
local Black, Frame, TextColor = ColorRgb(0, 0, 0), ColorRgb(1, 1, 1), ColorRgb(1, 1, 1)
local Red, Yellow, Green, Blue, Magenta =
  ColorRgb(1, 0, 0),
  ColorRgb(1, 1, 0),
  ColorRgb(0, 0.8, 0),
  ColorRgb(0.2, 0.4, 1),
  ColorRgb(1, 0, 1)

local CaseNames = { 'Image', 'Text', 'Flex', 'Element' }

---@class H3UI.CropProbeCount
---@field inside integer
---@field outside integer

---@type table<string, H3UI.CropProbeCount>
local counts = {}

---@type openmw.ui.Element?
local rootElement
---@type openmw.ui.Element?
local nestedElement
local framesUntilScreenshot = 0

---@return nil
local function resetCounts()
  for index = 1, #CaseNames do
    counts[CaseNames[index]] = { inside = 0, outside = 0 }
  end
end

---@param name string
---@param originX number
---@param originY number
---@return openmw.async.Callback
local function pointerProbe(name, originX, originY)
  return async:callback(function(event)
    local x, y = event.offset.x + originX, event.offset.y + originY
    local count = counts[name]
    local inside = x >= 0 and y >= 0 and x < ViewportSize and y < ViewportSize

    if inside then
      if count.inside == 0 then
        Print(StrFormat('%s %s: pointer event inside the frame at (%d, %d)', Prefix, name, x, y))
      end
      count.inside = count.inside + 1
      return
    end

    if count.outside == 0 then
      Print(StrFormat('%s %s: pointer event OUTSIDE the frame at (%d, %d)', Prefix, name, x, y))
      ui.showMessage(StrFormat('%s: pointer event outside its frame', name))
    end
    count.outside = count.outside + 1
  end)
end

---@param color openmw.util.Color
---@param position openmw.util.Vector2
---@param size openmw.util.Vector2
---@param events? table
---@return openmw.ui.Layout
local function fill(color, position, size, events)
  return {
    type = UiType.Image,
    props = { resource = White, color = color, position = position, size = size },
    events = events,
  }
end

---@return openmw.ui.Layout
local function imageChild()
  return fill(
    Red,
    Vector2(ChildOffset, ChildOffset),
    Vector2(ChildSize, ChildSize),
    { mouseMove = pointerProbe('Image', ChildOffset, ChildOffset) }
  )
end

---@return openmw.ui.Layout
local function textChild()
  return {
    type = UiType.Text,
    props = {
      text = StrRep('CROP CROP CROP CROP\n', 8),
      textSize = 24,
      textColor = Yellow,
      multiline = true,
      autoSize = false,
      position = Vector2(ChildOffset, ChildOffset),
      size = Vector2(ChildSize, ChildSize),
    },
    events = { mouseMove = pointerProbe('Text', ChildOffset, ChildOffset) },
  }
end

---@return openmw.ui.Layout
local function flexChild()
  local rows = {}
  for index = 1, RowCount do
    rows[index] = {
      type = UiType.Image,
      props = {
        resource = White,
        color = index % 2 == 1 and Green or Blue,
        size = Vector2(ChildSize, RowHeight),
      },
      events = {
        mouseMove = pointerProbe('Flex', ChildOffset, ChildOffset + (index - 1) * RowHeight),
      },
    }
  end

  return {
    type = UiType.Flex,
    props = {
      horizontal = false,
      autoSize = false,
      position = Vector2(ChildOffset, ChildOffset),
      size = Vector2(ChildSize, ChildSize),
    },
    content = UiContent(rows),
  }
end

---@return openmw.ui.Element
local function elementChild()
  nestedElement = UiCreate {
    type = UiType.Widget,
    props = {
      position = Vector2(ChildOffset, ChildOffset),
      size = Vector2(ChildSize, ChildSize),
    },
    content = UiContent {
      fill(
        Magenta,
        Vector2(0, 0),
        Vector2(ChildSize, ChildSize),
        { mouseMove = pointerProbe('Element', ChildOffset, ChildOffset) }
      ),
    },
  }

  return nestedElement
end

---@param text string
---@param position openmw.util.Vector2
---@return openmw.ui.Layout
local function label(text, position)
  return {
    type = UiType.Text,
    props = { text = text, textSize = 16, textColor = TextColor, position = position },
  }
end

---@param children openmw.ui.LayoutOrElement[]
---@param index integer
---@param child openmw.ui.LayoutOrElement
---@return nil
local function addCase(children, index, child)
  local x = FirstCaseX + (index - 1) * CaseSpacing
  local frameSize = ViewportSize + 2 * FrameWidth

  children[#children + 1] = label(CaseNames[index], Vector2(x, LabelY))
  children[#children + 1] =
    fill(Frame, Vector2(x - FrameWidth, CaseY - FrameWidth), Vector2(frameSize, frameSize))
  children[#children + 1] = {
    type = UiType.Widget,
    name = StrFormat('viewport%s', CaseNames[index]),
    props = { position = Vector2(x, CaseY), size = Vector2(ViewportSize, ViewportSize) },
    content = UiContent {
      fill(Black, Vector2(0, 0), Vector2(ViewportSize, ViewportSize)),
      child,
    },
  }
end

---@return openmw.ui.Layout
local function makeLayout()
  local children = {
    {
      type = UiType.Image,
      props = { resource = White, color = Black, relativeSize = Vector2(1, 1) },
    },
  }

  addCase(children, 1, imageChild())
  addCase(children, 2, textChild())
  addCase(children, 3, flexChild())
  addCase(children, 4, elementChild())

  children[#children + 1] = label(
    'Cropped: colour stays inside each white frame. Not cropped: it spills 40 px past it.',
    Vector2(FirstCaseX, LegendY)
  )
  children[#children + 1] = label(
    'Sweep the pointer over and around all four frames, then press Insert.',
    Vector2(FirstCaseX, LegendY + 22)
  )

  return {
    layer = 'Windows',
    type = UiType.Widget,
    name = 'H3UICropProbe',
    props = { position = RootPosition, size = RootSize },
    content = UiContent(children),
  }
end

---@return boolean
local function isVisible() return rootElement ~= nil end

---@return nil
local function summary()
  for index = 1, #CaseNames do
    local name = CaseNames[index]
    local count = counts[name]
    Print(
      StrFormat(
        '%s summary %s: pointer events inside=%d outside=%d',
        Prefix,
        name,
        count.inside,
        count.outside
      )
    )
  end
end

---@return nil
local function destroy()
  local root, nested = rootElement, nestedElement
  rootElement, nestedElement = nil, nil
  framesUntilScreenshot = 0

  if nested then nested:destroy() end
  if root then root:destroy() end
end

---@return nil
local function show()
  if isVisible() then return end

  resetCounts()
  local screen = ui.screenSize()
  Print(
    StrFormat(
      '%s opened: screen %dx%d, frames %d px, children %d px at offset %d',
      Prefix,
      screen.x,
      screen.y,
      ViewportSize,
      ChildSize,
      ChildOffset
    )
  )

  I.UI.setMode(InterfaceMode, NoWindows)
  rootElement = UiCreate(makeLayout())
  framesUntilScreenshot = ScreenshotDelayFrames
end

---@param leaveMode boolean
---@return nil
local function hide(leaveMode)
  if not isVisible() then return end

  summary()
  destroy()
  Print(StrFormat('%s closed', Prefix))

  if leaveMode then I.UI.removeMode(InterfaceMode) end
end

---@return nil
local function takeScreenshot()
  if openmwDebug.takeScreenshot then
    openmwDebug.takeScreenshot()
    Print(StrFormat('%s screenshot requested', Prefix))
  else
    Print(StrFormat('%s this build cannot take a screenshot from Lua; take one by hand', Prefix))
    ui.showMessage 'Crop probe: take a screenshot now'
  end
end

resetCounts()

return {
  interfaceName = 'H3UICropProbe',
  interface = {
    show = show,
    hide = function() hide(true) end,
    isVisible = isVisible,
  },
  engineHandlers = {
    onKeyPress = function(key)
      if key.code ~= InsertKey then return end

      if isVisible() then
        hide(true)
      else
        show()
      end
    end,
    onFrame = function()
      if framesUntilScreenshot == 0 then return end

      framesUntilScreenshot = framesUntilScreenshot - 1
      if framesUntilScreenshot == 0 then takeScreenshot() end
    end,
  },
  eventHandlers = {
    UiModeChanged = function(eventData)
      if eventData.oldMode == InterfaceMode and eventData.newMode ~= InterfaceMode then
        hide(false)
      end
    end,
  },
}
