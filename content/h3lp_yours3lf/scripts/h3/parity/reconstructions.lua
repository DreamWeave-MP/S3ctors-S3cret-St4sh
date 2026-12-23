---@omw-context player

local core = require 'openmw.core'
local self = require 'openmw.self'
local types = require 'openmw.types'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local calendar = require 'openmw_aux.calendar'

-- Every script has its own copy of each module, and the appearance module has no themes until the
-- facade has loaded beside it. Nothing else in the capture script loads the facade.
require 'scripts.h3.ui'

local appearance = require 'scripts.h3.ui.appearance'
local inset = require 'scripts.h3.components.inset'
local metrics = require 'scripts.h3.parity.vanillaMetrics'
local nearestOf = require 'scripts.h3.parity.target'
local surface = require 'scripts.h3.ui.surface'
local textures = require 'scripts.h3.ui.textures'

-- The components a reconstruction is built from. A capture builds from the bare components, which
-- draw one state and never change. The component test harness passes a scope instead, and the
-- same window then scrolls, takes focus and drags.
---@type table<string, fun(options: table): openmw.ui.Layout>
local Bare = {
  button = require 'scripts.h3.components.button',
  column = require 'scripts.h3.components.column',
  itemSlot = require 'scripts.h3.components.itemSlot',
  meter = require 'scripts.h3.components.meter',
  row = require 'scripts.h3.components.row',
  scroll = require('scripts.h3.components.scroll').build,
  slider = require 'scripts.h3.components.slider',
  text = require 'scripts.h3.components.text',
  textInput = require 'scripts.h3.components.textInput',
  window = require 'scripts.h3.components.window',
}
local kit = Bare

-- What a live window does when it is moved or an item is dropped in it; nil in a capture.
---@type H3UI.ParityLive?
local live

local Assert, MathCeil, MathFloor, MathMax, ToNumber, ToString =
  assert, math.ceil, math.floor, math.max, tonumber, tostring
local StrFormat, StrGmatch, StrGsub, StrLower, StrMatch, TableSort =
  string.format, string.gmatch, string.gsub, string.lower, string.match, table.sort

local GetGameTime, GetGmst, L10n = core.getGameTime, core.getGMST, core.l10n
local UiAlignment, UiContent, UiLayers, UiType, UtilVector2 =
  ui.ALIGNMENT, ui.content, ui.layers, ui.TYPE, util.vector2

---@type H3UI.VanillaMetrics
local Metrics = metrics

-- Values the engine sets in C++ rather than in a layout or skin, at the metrics' engine commit.
local Engine = {
  -- MessageBox::MessageBox, apps/openmw/mwgui/messagebox.cpp.
  messageBottomPadding = 48,
  -- InteractiveMessageBox::InteractiveMessageBox: the text's widest, the one padding it uses
  -- above the text, between text and buttons, between buttons and below them, and how many of
  -- them the client area is wider than the text.
  interactiveTextWidth = 400,
  interactivePadding = 10,
  interactiveWidthPaddings = 3,
  -- ConfirmationDialog::askForConfirmation, apps/openmw/mwgui/confirmationdialog.cpp: the window
  -- is the message's size plus these, frame included.
  confirmationWidthMargin = 24,
  confirmationHeightMargin = 60,
  -- CountDialog::openCountDialog, apps/openmw/mwgui/countdialog.cpp: the window is
  -- max(item text width + 160, 320) wide, which is 320 for an item name under 160 pixels.
  countWidth = 320,
  -- InfoBoxDialog::onOpen, apps/openmw/mwgui/class.cpp: layoutVertically margins.
  infoButtonMargin = 6,
  infoMainMargin = 10,
  -- Box::Box, components/widgets/box.cpp: the spacing of a box that declares none.
  boxSpacing = 4,
  -- [Windows] in files/settings-default.cfg: where a window opens and how large, as fractions
  -- of the screen. A player who has moved a window has other numbers in settings.cfg, which Lua
  -- cannot read, so a capture run needs the defaults.
  windows = {
    container = { 0.49, 0.54, 0.39, 0.38 },
    dialogue = { 0.15, 0.5, 0.7, 0.45 },
    inventory = { 0.015, 0.54, 0.45, 0.38 },
    spells = { 0.63, 0.39, 0.36, 0.51 },
    stats = { 0.015, 0.015, 0.4275, 0.45 },
  },
  -- [GUI] font size in the same file, and the line a list of texts advances by: font size + 2
  -- (StatsWindow::addValueItem, apps/openmw/mwgui/statswindow.cpp).
  fontSize = 16,
  lineHeight = 18,
  -- StatsWindow::updateSkillArea: the indent of a row, the width set aside for its value, the
  -- room kept for the scroll bar, and what addValueItem adds to the value's text width.
  skillIndent = 10,
  skillValueWidth = 40,
  skillBarRoom = 24,
  -- ItemView::layoutWidgets: the cell an item takes, and what the bar takes from the view's
  -- height once the columns outgrow it.
  itemCell = 42,
  itemBarRoom = 18,
  -- SpellView::addGroup and layoutWidgets: the height of a group's title, and what the bar
  -- takes from the lines' width.
  groupHeight = 24,
  spellBarRoom = 18,
  -- The fallback colours a Morrowind.ini gives the three bars (FontColor_color_health, _magic and
  -- _fatigue), which the progress skins ask for by name.
  barColours = {
    health = util.color.rgb(200 / 255, 60 / 255, 30 / 255),
    magic = util.color.rgb(53 / 255, 69 / 255, 159 / 255),
    fatigue = util.color.rgb(0, 150 / 255, 60 / 255),
  },
}

-- The item #11's capture steps drag a stack of, so the count window's texts are known.
local CountItem, CountItemCount = 'ingred_ash_yam_01', 5

local EmptyList, FullSize, NoGrowth = {}, UtilVector2(1, 1), UtilVector2(0, 0)

---@param tag string
---@return string
local function resolveTag(tag)
  local context, key = StrMatch(tag, '^([^:]+):(.+)$')
  if context then return L10n(context)(key) end

  return ToString(GetGmst(tag) or tag)
end

---@param value string
---@return string
local function resolveTags(value) return (StrGsub(value, '#{([^}]+)}', resolveTag)) end

---@param widget H3UI.VanillaWidget
---@param key string
---@return string?
local function property(widget, key)
  local properties = widget.properties or EmptyList
  for index = 1, #properties do
    local pair = properties[index]
    if pair[1] == key then return pair[2] end
  end

  return nil
end

---@param widget H3UI.VanillaWidget
---@param key string
---@return string?
local function userString(widget, key)
  local userStrings = widget.userStrings or EmptyList
  for index = 1, #userStrings do
    local pair = userStrings[index]
    if pair[1] == key then return pair[2] end
  end

  return nil
end

---@param align? string
---@return H3UI.ParityAlignFlags
local function alignFlags(align)
  if not align then return { bottom = false, left = true, right = false, top = true } end

  local flags = { bottom = false, left = false, right = false, top = false }
  for word in StrGmatch(align, '[^%s|]+') do
    if word == 'Left' or word == 'HStretch' or word == 'Stretch' or word == 'Default' then
      flags.left = true
    end
    if word == 'Right' or word == 'HStretch' or word == 'Stretch' then flags.right = true end
    if word == 'Top' or word == 'VStretch' or word == 'Stretch' or word == 'Default' then
      flags.top = true
    end
    if word == 'Bottom' or word == 'VStretch' or word == 'Stretch' then flags.bottom = true end
  end

  return flags
end

---@param textAlign? string
---@return openmw.ui.Alignment horizontal
---@return openmw.ui.Alignment vertical
local function textAlignment(textAlign)
  local flags = alignFlags(textAlign or 'Default')
  local horizontal = flags.left and not flags.right and UiAlignment.Start
    or flags.right and not flags.left and UiAlignment.End
    or UiAlignment.Center
  local vertical = flags.top and not flags.bottom and UiAlignment.Start
    or flags.bottom and not flags.top and UiAlignment.End
    or UiAlignment.Center

  return horizontal, vertical
end

-- MyGUI realigns a child only when its parent is resized (Widget::_setAlign): stretch grows it
-- with the parent, Right or Bottom alone keeps its distance to the far edge, and neither side
-- centres it. OpenMW layouts express each rule through relativeSize, relativePosition and anchor,
-- so the engine itself keeps the child aligned to whatever size H3UI gives its parent.
---@param widget H3UI.VanillaWidget
---@param parentSize openmw.util.Vector2 The parent client area's declared size.
---@param growth openmw.util.Vector2 How much larger than declared the reconstruction's root is.
---@return table props
local function placement(widget, parentSize, growth)
  local position = widget.position or { 0, 0, 0, 0 }
  local x, y, width, height = position[1], position[2], position[3], position[4]
  local flags = alignFlags(widget.align)
  local relativeX, relativeY, stretchX, stretchY, anchorX, anchorY = 0, 0, 0, 0, 0, 0

  if flags.left and flags.right then
    width, stretchX = width - parentSize.x, 1
  elseif flags.right then
    x, relativeX = x - parentSize.x, 1
  elseif not flags.left and growth.x ~= 0 then
    x, relativeX, anchorX = 0, 0.5, 0.5
  end

  if flags.top and flags.bottom then
    height, stretchY = height - parentSize.y, 1
  elseif flags.bottom then
    y, relativeY = y - parentSize.y, 1
  elseif not flags.top and growth.y ~= 0 then
    y, relativeY, anchorY = 0, 0.5, 0.5
  end

  return {
    anchor = UtilVector2(anchorX, anchorY),
    position = UtilVector2(x, y),
    relativePosition = UtilVector2(relativeX, relativeY),
    relativeSize = UtilVector2(stretchX, stretchY),
    size = UtilVector2(width, height),
  }
end

---@param width number
---@param height number
---@return openmw.ui.Layout
local function blank(width, height)
  return {
    type = UiType.Widget,
    props = { size = UtilVector2(width, height), ignorePointerEvents = true },
  }
end

-- The space a skin's frame takes around its Client child: left, top, and the total width and height.
---@param skinName? string
---@return integer[]
local function frameMargins(skinName)
  local skin = Metrics.skins[skinName or '']
  local size = skin and skin.size
  local children = skin and skin.children or EmptyList
  for index = 1, #children do
    local child = children[index]
    local offset = child.offset
    if child.name == 'Client' and size and offset then
      return { offset[1], offset[2], size[1] - offset[3], size[2] - offset[4] }
    end
  end

  return { 0, 0, 0, 0 }
end

-- An edit box skin is a thin frame around a Client that holds the text.
---@param widget H3UI.VanillaWidget
---@param props table
---@param label? string
---@param external? table
---@return openmw.ui.Layout
local function editBox(widget, props, label, external)
  local margins = frameMargins(widget.skin)
  local textAlign = property(widget, 'TextAlign')

  return surface.build {
    skin = appearance.chrome 'frame.thin',
    tint = appearance.token 'color.chromeBorder',
    alpha = appearance.token 'transparency.chrome',
    props = props,
    external = external,
    content = {
      kit.textInput {
        text = label or '',
        props = {
          autoSize = false,
          position = UtilVector2(margins[1], margins[2]),
          relativeSize = FullSize,
          size = UtilVector2(-margins[3], -margins[4]),
          textAlignH = textAlign and textAlignment(textAlign) or UiAlignment.Start,
        },
      },
    },
  }
end

-- MW_Box, openmw_box.skin.xml: a thin frame and nothing behind it. Children keep their places
-- against the widget itself, frame included.
---@param props table
---@param children openmw.ui.Layout[]
---@param external? table
---@return openmw.ui.Layout
local function boxed(props, children, external)
  return surface.build {
    skin = appearance.chrome 'frame.thin',
    tint = appearance.token 'color.chromeBorder',
    alpha = appearance.token 'transparency.chrome',
    props = props,
    external = external,
    content = children,
  }
end

local reconstruct

---@param widgets? H3UI.VanillaWidget[]
---@param parentSize openmw.util.Vector2
---@param context H3UI.ParityReconstructionContext
---@param flowing boolean|'HBox'|'VBox' The box whose Flex places the children, so they keep only their size.
---@return openmw.ui.Layout[]
local function reconstructChildren(widgets, parentSize, context, flowing)
  local children = {}
  local hidden = context.hidden or EmptyList
  widgets = widgets or EmptyList

  for index = 1, #widgets do
    local widget = widgets[index]
    if not hidden[widget.name or ''] then
      children[#children + 1] = reconstruct(widget, parentSize, context, flowing)
    end
  end

  return children
end

---@param widget H3UI.VanillaWidget
---@param parentSize openmw.util.Vector2
---@param context H3UI.ParityReconstructionContext
---@param flowing boolean|'HBox'|'VBox'
---@return openmw.ui.Layout
reconstruct = function(widget, parentSize, context, flowing)
  local props = placement(widget, parentSize, context.growth)
  local declared = widget.position
  local kind = widget.type
  local caption = context.texts[widget.name or ''] or property(widget, 'Caption')
  local label = caption and resolveTags(caption)

  local external
  if flowing then
    -- A box gives a child with no declared coordinates the size the child asks for.
    props = declared and { size = props.size } or {}
    -- HStretch fills the box's width: along an HBox, across a VBox.
    if userString(widget, 'HStretch') == 'true' then
      external = flowing == 'HBox' and { grow = 1 } or { stretch = 1 }
    end
  end

  -- What the engine fills in from C++: a list, a grid, a bar.
  local fill = context.fills and context.fills[widget.name or '']
  if fill then return fill(props, external) end

  if kind == 'AutoSizedButton' then
    -- AutoSizedWidget::notifySizeChange, components/widgets/box.cpp: the button takes the size
    -- its caption asks for, and one that expands to the left keeps its right edge.
    props.size, props.relativeSize = nil, nil
    if declared and not flowing and property(widget, 'ExpandDirection') == 'Left' then
      props.anchor = UtilVector2(1, props.anchor.y)
      props.position = UtilVector2(props.position.x + declared[3], props.position.y)
    end
    return kit.button { label = label, props = props, external = external }
  end

  if kind == 'Button' then
    return kit.button { label = label, props = props, external = external }
  end

  if kind == 'TextBox' or kind == 'AutoSizedTextBox' or property(widget, 'Static') == 'true' then
    -- A text box that names no alignment has its skin's.
    local skin = Metrics.skins[widget.skin or '']
    local horizontal, vertical = textAlignment(
      property(widget, 'TextAlign') or skin and property(skin --[[@as table]], 'TextAlign')
    )
    -- NormalText and SandBrightText are the brighter of the two text colours.
    if widget.skin == 'NormalText' or widget.skin == 'SandBrightText' then
      props.textColor = appearance.token 'color.header'
    end
    props.autoSize = kind == 'AutoSizedTextBox' or kind == 'AutoSizedEditBox'
    props.multiline = property(widget, 'MultiLine') ~= nil
    props.wordWrap = property(widget, 'WordWrap') == 'true'
    props.textAlignH = horizontal
    props.textAlignV = vertical
    return kit.text { text = label or '', props = props, external = external }
  end

  if kind == 'EditBox' or kind == 'NumericEditBox' then
    return editBox(widget, props, label, external)
  end

  declared = declared or { 0, 0, 0, 0 }
  -- H3UI's slider maps the pointer through a fixed track width (slider.lua), so a scroll bar that
  -- a box stretches, declared zero wide, has no reconstruction: its space stays empty.
  if kind == 'ScrollBar' and declared[3] <= 0 then
    return { type = UiType.Widget, external = external, props = props }
  end

  if kind == 'ScrollBar' then
    local range = context.sliderRange or 2
    local stretched = props.relativeSize and props.relativeSize.x ~= 0
    return kit.slider {
      min = 0,
      max = range - 1,
      value = context.sliderValue or 0,
      trackWidth = stretched and declared[3] + context.growth.x or declared[3],
      props = props,
    }
  end

  local inner = UtilVector2(declared[3], declared[4])
  if kind == 'HBox' or kind == 'VBox' then
    -- HBox::align and VBox::align, components/widgets/box.cpp, centre each child across the box.
    local spacing = ToNumber(property(widget, 'Spacing')) or Engine.boxSpacing
    local children = reconstructChildren(widget.widgets, inner, context, kind)
    local flex = kind == 'HBox' and kit.row or kit.column
    props.arrange = UiAlignment.Center
    -- A box with a place of its own keeps that size, and its stretching children share it.
    if not flowing then props.autoSize = false end
    return flex { gap = spacing, props = props, external = external, children = children }
  end

  if kind == 'Spacer' then return { type = UiType.Widget, external = { grow = 1 }, props = {} } end

  local children = reconstructChildren(widget.widgets, inner, context, false)
  if widget.skin == 'MW_Box' then return boxed(props, children, external) end

  return { type = UiType.Widget, props = props, external = external, content = UiContent(children) }
end

---@param layer string
---@return openmw.util.Vector2
local function layerSize(layer)
  local index = UiLayers.indexOf(layer)
  return (index and UiLayers[index].size) or ui.screenSize()
end

-- WindowModal::center, apps/openmw/mwgui/windowbase.cpp: integer division of the layer's free space.
---@param layer string
---@param size openmw.util.Vector2
---@return openmw.util.Vector2
local function centred(layer, size)
  local available = layerSize(layer)
  return UtilVector2(MathFloor((available.x - size.x) / 2), MathFloor((available.y - size.y) / 2))
end

---@param skin? string
---@return boolean
local function opaque(skin) return skin ~= nil and StrMatch(skin, 'NoTransp$') ~= nil end

---@param skin? string
---@return H3UI.ChromeFrame
local function frameFor(skin)
  if skin == 'HUD_Box' then return appearance.chrome 'frame.thin' end
  return appearance.chrome 'frame.thick'
end

---@param layoutName string
---@return H3UI.VanillaWidget
local function rootOf(layoutName) return Metrics.layouts[layoutName].widgets[1] end

---@param root H3UI.VanillaWidget
---@param children openmw.ui.Layout[]
---@param padding number
---@param props table
---@return openmw.ui.Layout
local function dialogSurface(root, children, padding, props)
  local layout = surface.build {
    skin = frameFor(root.skin),
    tint = appearance.token 'color.chromeBorder',
    alpha = appearance.token 'transparency.chrome',
    backgroundProps = {
      alpha = opaque(root.skin) and 1 or appearance.token 'transparency.menu',
      color = appearance.token 'color.background',
    },
    padding = padding,
    props = props,
    content = children,
  }
  layout.layer = root.layer
  return layout
end

-- A dialog of a set size: its children keep their declared places in the frame's client area.
---@param root H3UI.VanillaWidget
---@param size openmw.util.Vector2
---@param context H3UI.ParityReconstructionContext
---@return openmw.ui.Layout
local function fixedDialog(root, size, context)
  local position = root.position or { 0, 0, 0, 0 }
  local margins = frameMargins(root.skin)
  local clientSize = UtilVector2(position[3] - margins[3], position[4] - margins[4])

  return dialogSurface(
    root,
    reconstructChildren(root.widgets, clientSize, context, false),
    margins[1],
    { position = centred(root.layer or 'Windows', size), size = size }
  )
end

-- A dialog the engine sizes to its content: a centred column with the room the engine leaves
-- around it, frame included.
---@param root H3UI.VanillaWidget
---@param children openmw.ui.Layout[]
---@param sides number
---@param gap? number
---@return openmw.ui.Layout
local function fittedDialog(root, children, sides, gap)
  return dialogSurface(root, {
    inset(
      kit.column { gap = gap, props = { arrange = UiAlignment.Center }, children = children },
      true,
      sides,
      0
    ),
  }, 0, { relativePosition = UtilVector2(0.5, 0.5), anchor = UtilVector2(0.5, 0.5) })
end

---@param texts table<string, string>
---@param growth? openmw.util.Vector2
---@return H3UI.ParityReconstructionContext
local function contextWith(texts, growth) return { growth = growth or NoGrowth, texts = texts } end

---@param widget H3UI.VanillaWidget
---@param name string
---@return H3UI.VanillaWidget
local function childNamed(widget, name)
  local widgets = widget.widgets or EmptyList
  for index = 1, #widgets do
    if widgets[index].name == name then return widgets[index] end
  end
  error(StrFormat('%s has no child named %s', ToString(widget.name), name))
end

-- Where a layout declares a widget: left, top, width, height.
---@param widget H3UI.VanillaWidget
---@return integer[]
local function placed(widget) return Assert(widget.position, 'the widget declares no place') end

-- WindowBase, apps/openmw/mwgui/windowbase.cpp: a window's place and size are its settings times
-- the screen, as whole pixels.
---@param key string
---@return openmw.util.Vector2 position
---@return openmw.util.Vector2 size
local function windowRect(key)
  local fractions = Engine.windows[key]
  local screen = layerSize 'Windows'
  return UtilVector2(MathFloor(fractions[1] * screen.x), MathFloor(fractions[2] * screen.y)),
    UtilVector2(MathFloor(fractions[3] * screen.x), MathFloor(fractions[4] * screen.y))
end

-- A window with a caption. H3UI's window puts its body where the skin puts its Client.
---@param root H3UI.VanillaWidget
---@param key string Its name in the settings.
---@param title string
---@param children openmw.ui.Layout[]
---@return openmw.ui.Layout
local function captionedWindow(root, key, title, children)
  local position, size = windowRect(key)
  local layout = kit.window {
    title = title,
    position = position,
    size = size,
    padding = 0,
    movable = live ~= nil,
    onMove = live and live.invalidate,
    resizable = false,
    pinnable = root.skin == 'MW_Window_Pinnable',
    children = children,
  }
  layout.layer = root.layer
  return layout
end

-- One line of a list the engine builds in C++: a text of a text skin, placed in pixels. The
-- sand skins put their text at the bottom of the line, and SandText one pixel above that.
---@param label string
---@param left number
---@param top number
---@param skin 'SandText'|'SandTextRight'|'SandBrightText'
---@return openmw.ui.Layout
local function line(label, left, top, skin)
  local right = skin == 'SandTextRight'
  return kit.text {
    text = label,
    props = {
      anchor = UtilVector2(right and 1 or 0, 1),
      position = UtilVector2(left, top + Engine.lineHeight + (skin == 'SandText' and -1 or 0)),
      textColor = skin == 'SandBrightText' and appearance.token 'color.header' or nil,
    },
  }
end

-- A ProgressBar's text is a child of its Client, which the MW_Progress skins inset two pixels,
-- so a text as wide as the bar is centred two pixels right of the bar's middle. MW_ChargeBar
-- gives its text the bar's width and two pixels less than its height.
local ProgressNudge, ChargeNudge = UtilVector2(2, 0), UtilVector2(0, -1)

-- A bar of the progress skins: the fill inside a thin frame, which H3UI's meter draws itself,
-- and the numbers over it.
---@param props table
---@param stat { current: number, base: number, modifier: number }
---@param colour openmw.util.Color
---@param nudge openmw.util.Vector2 How far from the bar's middle its skin puts the middle of the text.
---@return openmw.ui.Layout
local function statBar(props, stat, colour, nudge)
  local current, maximum = MathFloor(stat.current), MathFloor(stat.base + stat.modifier)
  return {
    type = UiType.Widget,
    props = props,
    content = UiContent {
      kit.meter {
        value = current,
        max = maximum,
        fillProps = { color = colour },
        emptyProps = { alpha = 0 },
        -- The meter has a size of its own unless it is given one.
        props = { relativeSize = FullSize, size = UtilVector2(0, 0) },
      },
      kit.text {
        text = StrFormat('%d/%d', current, maximum),
        props = {
          anchor = UtilVector2(0.5, 0.5),
          position = nudge,
          relativePosition = UtilVector2(0.5, 0.5),
        },
      },
    },
  }
end

-- A line whose text sits at mid height, as the button and list skins put it.
---@param label string
---@param left number
---@param top number
---@param height number
---@param options? { bright?: boolean, right?: boolean }
---@return openmw.ui.Layout
local function centredLine(label, left, top, height, options)
  return kit.text {
    text = label,
    props = {
      anchor = UtilVector2(options and options.right and 1 or 0, 0.5),
      position = UtilVector2(left, top + height / 2),
      textColor = options and options.bright and appearance.token 'color.header' or nil,
    },
  }
end

-- MW_HLine: a rule two pixels thick at mid height of the room it is given.
---@param left number
---@param top number
---@param width number
---@return openmw.ui.Layout
local function rule(left, top, width)
  return {
    type = UiType.Image,
    props = {
      resource = textures.create { path = 'white' },
      color = appearance.token 'color.chromeBorder',
      position = UtilVector2(left, top + Engine.lineHeight / 2 - 1),
      size = UtilVector2(width, 2),
    },
  }
end

-- A pane the engine sizes in C++. Its children keep their places against the size the layout
-- declares, so they stretch with what the engine gave it.
---@param widget H3UI.VanillaWidget
---@param position openmw.util.Vector2
---@param size openmw.util.Vector2
---@param context H3UI.ParityReconstructionContext
---@return openmw.ui.Layout
local function pane(widget, position, size, context)
  local declared = placed(widget)
  return {
    type = UiType.Widget,
    props = { position = position, size = size },
    content = UiContent(
      reconstructChildren(widget.widgets, UtilVector2(declared[3], declared[4]), context, false)
    ),
  }
end

-- The size a stretching widget has once its parent, declared at one size, has another.
---@param widget H3UI.VanillaWidget
---@param declaredParent integer[]|openmw.util.Vector2 x, y, width, height, or a size.
---@param parentSize openmw.util.Vector2
---@return openmw.util.Vector2
local function stretched(widget, declaredParent, parentSize)
  local declared = placed(widget)
  local width = declaredParent.x or declaredParent[3]
  local height = declaredParent.y or declaredParent[4]
  return UtilVector2(declared[3] + parentSize.x - width, declared[4] + parentSize.y - height)
end

-- What a window's Client is declared at, and what it has on screen: the window less the frame
-- of its skin.
---@param root H3UI.VanillaWidget
---@param size openmw.util.Vector2 The window on screen.
---@return openmw.util.Vector2 declared
---@return openmw.util.Vector2 actual
local function clientSizes(root, size)
  local margins = frameMargins(root.skin)
  local frame = UtilVector2(margins[3], margins[4])
  local declared = placed(root)
  return UtilVector2(declared[3], declared[4]) - frame, size - frame
end

-- The whole of a window's body, for children placed in pixels.
---@param children openmw.ui.Layout[]
---@return openmw.ui.Layout
local function body(children)
  return { type = UiType.Widget, props = { relativeSize = FullSize }, content = UiContent(children) }
end

-- SortFilterItemModel, apps/openmw/mwgui/sortfilteritemmodel.cpp: worn items first, then by
-- kind in this order, then by name.
local ItemOrder = {
  types.Weapon,
  types.Armor,
  types.Clothing,
  types.Potion,
  types.Ingredient,
  types.Apparatus,
  types.Book,
  types.Light,
  types.Miscellaneous,
  types.Lockpick,
  types.Repair,
  types.Probe,
}

---@param item openmw.LObject
---@return integer
local function itemOrder(item)
  for index = 1, #ItemOrder do
    if ItemOrder[index].objectIsInstance(item) then return index end
  end
  return #ItemOrder + 1
end

-- ItemView, apps/openmw/mwgui/itemview.cpp, in the MW_ItemView skin: a thin frame around a view
-- that scrolls sideways, the items in columns of as many 42 pixel cells as fit its height.
---@param props table
---@param size openmw.util.Vector2 The size the view has on screen.
---@param inventory openmw.core.Inventory
---@param worn? fun(item: openmw.LObject): boolean
---@return openmw.ui.Layout
local function itemView(props, size, inventory, worn)
  local cell = Engine.itemCell
  local viewSize = size - UtilVector2(7, 7)
  local items = {}
  local all = inventory:getAll()
  for index = 1, #all do
    local item = all[index]
    items[index] = {
      item = item,
      worn = worn ~= nil and worn(item),
      order = itemOrder(item),
      name = StrLower(item.type.record(item).name),
    }
  end
  TableSort(items, function(left, right)
    if left.worn ~= right.worn then return left.worn end
    if left.order ~= right.order then return left.order < right.order end
    return left.name < right.name
  end)

  local height = viewSize.y
  local rows = MathMax(MathFloor(height / cell), 1)
  if MathCeil(#items / rows) > MathFloor(viewSize.x / cell) then
    height = height - Engine.itemBarRoom
    rows = MathMax(MathFloor(height / cell), 1)
  end

  local slots = {}
  for index = 1, #items do
    local entry = items[index]
    local item = entry.item
    slots[index] = kit.itemSlot {
      resource = { path = item.type.record(item).icon },
      count = item.count > 1 and item.count or nil,
      selected = entry.worn,
      name = item.type.record(item).name,
      draggable = live ~= nil,
      onDrop = live and live.onDrop,
      iconProps = { size = UtilVector2(32, 32) },
      props = {
        position = UtilVector2(MathFloor((index - 1) / rows) * cell, (index - 1) % rows * cell),
        size = UtilVector2(cell, cell),
      },
    }
  end

  return boxed(props, {
    kit.scroll {
      direction = 'horizontal',
      props = { position = UtilVector2(3, 3), size = viewSize },
      contentSize = MathMax(MathCeil(#items / rows), 1) * cell,
      children = slots,
    },
  })
end

-- The object a window is about: the nearest one of the record its manifest entry names.
---@param entry H3UI.ParityManifestEntry
---@return openmw.LObject
local function targetOf(entry)
  if entry.object then return entry.object end

  local wanted = entry.opens.target --[[@as string]]
  return Assert(nearestOf(wanted), StrFormat('no %s is near the player', wanted))
end

-- StatsWindow, apps/openmw/mwgui/statswindow.cpp.
---@return openmw.ui.Layout
local function statsWindow()
  local root = rootOf 'stats_window'
  local _, size = windowRect 'stats'
  local leftPane, rightPane = childNamed(root, 'LeftPane'), childNamed(root, 'RightPane')
  local record = Assert(types.NPC.record(self), 'The player has no NPC record')
  local dynamic = types.Actor.stats.dynamic
  local lineHeight = Engine.lineHeight

  -- StatsWindow::onWindowResize: the panes share the window's own width, frame included, by
  -- the ratio the layout gives.
  local ratio = ToNumber(userString(leftPane, 'LeftPaneRatio')) or 0.44
  local leftWidth = MathFloor(ratio * size.x)
  local rightWidth = MathFloor((1 - ratio) * size.x)

  -- StatsWindow::StatsWindow: one line an attribute, its value against the right edge.
  local function attributes(props)
    local lines = {}
    local records = core.stats.Attribute.records
    for index = 1, #records do
      local attribute = records[index]
      local top = (index - 1) * lineHeight
      local value = types.Actor.stats.attributes[attribute.id](self).modified
      local number = line(ToString(MathFloor(value)), 0, top, 'SandTextRight')
      number.props.relativePosition = UtilVector2(1, 0)
      lines[#lines + 1] = line(attribute.name, 0, top, 'SandText')
      lines[#lines + 1] = number
    end
    return { type = UiType.Widget, props = props, content = UiContent(lines) }
  end

  -- StatsWindow::updateSkillArea: the class's major and minor skills, every other skill, the
  -- birthsign, reputation and bounty, one line each with a rule between groups.
  local skillBox = childNamed(rightPane, 'Skills')
  local skillView = childNamed(skillBox, 'SkillView')
  local declaredPane, declaredView = placed(rightPane), placed(skillView)
  local viewSize = UtilVector2(
    declaredView[3] + rightWidth - declaredPane[3],
    declaredView[4] + size.y - declaredPane[4]
  )
  local valueRight = viewSize.x - Engine.skillBarRoom

  local function skills(props)
    local lines, top = {}, 0

    local function separate()
      if #lines == 0 then return end
      lines[#lines + 1] = rule(Engine.skillIndent, top, valueRight - Engine.skillIndent - 4)
      top = top + lineHeight
    end

    local function group(label)
      separate()
      lines[#lines + 1] = line(resolveTags(label), 0, top, 'SandBrightText')
      top = top + lineHeight
    end

    local function item(label, value)
      lines[#lines + 1] = line(label, Engine.skillIndent, top, 'SandText')
      if value then lines[#lines + 1] = line(value, valueRight, top, 'SandTextRight') end
      top = top + lineHeight
    end

    local function skill(id)
      local value = types.NPC.stats.skills[id](self).modified
      item(core.stats.Skill.record(id).name, ToString(MathFloor(value)))
    end

    local class = Assert(types.NPC.classes.record(record.class))
    local listed = {}
    local groups = {
      { '#{sSkillClassMajor}', class.majorSkills },
      { '#{sSkillClassMinor}', class.minorSkills },
    }
    for index = 1, #groups do
      group(groups[index][1])
      local ids = groups[index][2]
      for position = 1, #ids do
        listed[ids[position]] = true
        skill(ids[position])
      end
    end

    group '#{sSkillClassMisc}'
    local all = core.stats.Skill.records
    for index = 1, #all do
      if not listed[all[index].id] then skill(all[index].id) end
    end

    local sign = types.Player.getBirthSign(self)
    if sign and sign ~= '' then
      group '#{sBirthSign}'
      item(types.Player.birthSigns.record(sign).name)
    end

    separate()
    item(resolveTags '#{sReputation}', '0')
    item(resolveTags '#{sBounty}', ToString(types.Player.getCrimeLevel(self)))

    return kit.scroll {
      props = { position = props.position, size = viewSize },
      contentSize = top,
      children = lines,
    }
  end

  local context = contextWith {
    LevelText = ToString(types.Actor.stats.level(self).current),
    RaceText = Assert(types.NPC.races.record(record.race)).name,
    ClassText = Assert(types.NPC.classes.record(record.class)).name,
  }
  context.fills = {
    AttributeView = attributes,
    SkillView = skills,
    HBar = function(props)
      return statBar(props, Assert(dynamic.health(self)), Engine.barColours.health, ProgressNudge)
    end,
    MBar = function(props)
      return statBar(props, Assert(dynamic.magicka(self)), Engine.barColours.magic, ProgressNudge)
    end,
    FBar = function(props)
      return statBar(props, Assert(dynamic.fatigue(self)), Engine.barColours.fatigue, ProgressNudge)
    end,
  }

  return captionedWindow(root, 'stats', record.name, {
    body {
      pane(leftPane, UtilVector2(0, 0), UtilVector2(leftWidth, size.y), context),
      pane(rightPane, UtilVector2(leftWidth, 0), UtilVector2(rightWidth, size.y), context),
    },
  })
end

-- InventoryWindow, apps/openmw/mwgui/inventorywindow.cpp.
---@return openmw.ui.Layout
local function inventoryWindow()
  local root = rootOf 'inventory_window'
  local _, size = windowRect 'inventory'
  local leftPane, rightPane = childNamed(root, 'LeftPane'), childNamed(root, 'RightPane')
  local avatar = childNamed(leftPane, 'Avatar')
  local armorRating = childNamed(avatar, 'ArmorRating')
  local view = childNamed(rightPane, 'ItemView')

  -- InventoryWindow::adjustPanes: the avatar keeps one shape, half as wide as it is tall, and
  -- the items take the rest of the window.
  local paneHeight = size.y - 44
  local leftWidth = MathFloor((paneHeight - placed(armorRating)[4]) * 0.5)
  local leftSize = UtilVector2(leftWidth, paneHeight)
  local rightSize = UtilVector2(size.x - 12 - leftWidth - 15, paneHeight)

  -- WindowManager::setSelectedWeapon and unsetSelectedWeapon name the window after the weapon
  -- in hand.
  local equipment = types.Actor.getEquipment(self) --[[@as table<integer, openmw.LObject>]]
  local weapon = equipment[types.Actor.EQUIPMENT_SLOT.CarriedRight]
  local title = weapon
      and types.Weapon.objectIsInstance(weapon)
      and types.Weapon.record(weapon).name
    or resolveTags '#{sSkillHandtohand}'

  -- NPC::getArmorRating for a body with no armour on it: every part counts its share of the
  -- unarmored skill squared, and the shares come to one. Lua is not told the rating itself.
  local unarmored = types.NPC.stats.skills.unarmored(self).modified
  local rating =
    MathFloor(GetGmst 'fUnarmoredBase1' * unarmored * GetGmst 'fUnarmoredBase2' * unarmored)

  local context = contextWith { ArmorRating = StrFormat('#{sArmor}: %d', rating) }
  context.hidden = { BtnL1Image = true, BtnR1Image = true }
  context.fills = {
    -- InventoryWindow::onOpen shows every kind of item, and marks that button.
    AllButton = function(_, external)
      return kit.button {
        label = resolveTags '#{sAllTab}',
        labelProps = { textColor = appearance.token 'color.active' },
        external = external,
      }
    end,
    AvatarImage = function(props) return { type = UiType.Widget, props = props } end,
    EncumbranceBar = function(props)
      local carried = MathCeil(types.Actor.getEncumbrance(self))
      local capacity = MathFloor(types.Actor.getCapacity(self))
      return statBar(
        props,
        { current = carried, base = capacity, modifier = 0 },
        Engine.barColours.magic,
        ChargeNudge
      )
    end,
    ItemView = function(props)
      return itemView(
        props,
        stretched(view, rightPane.position, rightSize),
        types.Actor.inventory(self),
        function(item) return types.Actor.hasEquipped(self, item) end
      )
    end,
  }

  return captionedWindow(root, 'inventory', title, {
    body {
      pane(leftPane, UtilVector2(0, 0), leftSize, context),
      pane(rightPane, UtilVector2(leftWidth + 4, 0), rightSize, context),
    },
  })
end

-- ContainerWindow, apps/openmw/mwgui/container.cpp.
---@param entry H3UI.ParityManifestEntry
---@return openmw.ui.Layout
local function containerWindow(entry)
  local root = rootOf 'container_window'
  local _, size = windowRect 'container'
  local declared, client = clientSizes(root, size)
  local container = targetOf(entry)
  local view = childNamed(root, 'ItemView')

  local context = contextWith {}
  context.hidden = { DisposeCorpseButton = true }
  context.fills = {
    ItemView = function(props)
      return itemView(
        props,
        stretched(view, declared, client),
        types.Container.inventory(container)
      )
    end,
  }

  return captionedWindow(root, 'container', types.Container.record(container).name, {
    body(reconstructChildren(root.widgets, declared, context, false)),
  })
end

-- SpellWindow and SpellView, apps/openmw/mwgui/spellwindow.cpp and spellview.cpp.
---@return openmw.ui.Layout
local function spellWindow()
  local root = rootOf 'spell_window'
  local _, size = windowRect 'spells'
  local declared, client = clientSizes(root, size)
  local view = childNamed(root, 'SpellView')
  local viewSize = stretched(view, declared, client)
  local lineHeight = Engine.lineHeight

  -- WindowManager::setSelectedSpell, setSelectedEnchantItem and unsetSelectedSpell name the
  -- window after what is ready to cast.
  local selectedSpell = types.Actor.getSelectedSpell(self)
  local selectedItem = types.Actor.getSelectedEnchantedItem(self)
  local title = selectedSpell and selectedSpell.name
    or selectedItem and selectedItem.type.record(selectedItem).name
    or resolveTags '#{Interface:None}'

  -- SpellModel::update: powers, then spells, then the enchanted items that are cast, each
  -- group by name.
  local SpellType = core.magic.SPELL_TYPE
  local EnchantmentType = core.magic.ENCHANTMENT_TYPE
  local groups = {
    { title = '#{sPowers}', lines = {} },
    { title = '#{sSpells}', cost = '#{sCostChance}', lines = {} },
    { title = '#{sMagicItem}', cost = '#{sCostCharge}', lines = {} },
  }
  local known = types.Actor.spells(self)
  for index = 1, #known do
    local spell = known[index]
    if spell.type == SpellType.Power then
      local lines = groups[1].lines
      lines[#lines + 1] = { name = spell.name }
    elseif spell.type == SpellType.Spell then
      -- The engine follows the cost with the chance of casting, which Lua is not told.
      local lines = groups[2].lines
      lines[#lines + 1] = { name = spell.name, cost = ToString(spell.cost) }
    end
  end
  local carried = types.Actor.inventory(self):getAll()
  for index = 1, #carried do
    local item = carried[index]
    local record = item.type.record(item)
    local enchantment = record.enchant and core.magic.enchantments.records[record.enchant]
    if
      enchantment
      and (
        enchantment.type == EnchantmentType.CastOnUse
        or enchantment.type == EnchantmentType.CastOnce
      )
    then
      local charge = types.Item.itemData(item).enchantmentCharge or enchantment.charge
      local lines = groups[3].lines
      lines[#lines + 1] = {
        name = record.name,
        cost = StrFormat('%d/%d', enchantment.cost, MathFloor(charge)),
      }
    end
  end

  -- SpellView::layoutWidgets, in the MW_SpellView skin: a thin frame around a view that keeps
  -- four pixels each side of its lines, and room for the bar once the lines outgrow it.
  local function spells(props)
    local scrollSize = viewSize - UtilVector2(7, 7)
    local total = 0
    for index = 1, #groups do
      local count = #groups[index].lines
      if count > 0 then total = total + Engine.groupHeight + count * lineHeight end
      if count > 0 and total > Engine.groupHeight + count * lineHeight then
        total = total + lineHeight
      end
    end
    local width = scrollSize.x - (total > scrollSize.y and Engine.spellBarRoom or 0)
    local right = width - 4

    local lines, top = {}, 0
    for index = 1, #groups do
      local group = groups[index]
      if #group.lines > 0 then
        if top > 0 then
          lines[#lines + 1] = rule(4, top, width - 8)
          top = top + lineHeight
        end
        local bright = { bright = true }
        lines[#lines + 1] =
          centredLine(resolveTags(group.title), 4, top, Engine.groupHeight, bright)
        if group.cost then
          lines[#lines + 1] = centredLine(
            resolveTags(group.cost),
            right,
            top,
            Engine.groupHeight,
            { bright = true, right = true }
          )
        end
        top = top + Engine.groupHeight

        TableSort(
          group.lines,
          function(left, after) return StrLower(left.name) < StrLower(after.name) end
        )
        for position = 1, #group.lines do
          local spell = group.lines[position]
          lines[#lines + 1] = centredLine(spell.name, 4, top, lineHeight)
          if spell.cost then
            lines[#lines + 1] = centredLine(spell.cost, right, top, lineHeight, { right = true })
          end
          top = top + lineHeight
        end
      end
    end

    return boxed(props, {
      kit.scroll {
        props = { position = UtilVector2(3, 3), size = scrollSize },
        contentSize = top,
        children = lines,
      },
    })
  end

  -- SpellWindow::SpellWindow: the filter stops three pixels short of the Delete button, which
  -- is as wide as its caption asks. Lua cannot measure text, so one row holds both and the
  -- filter takes what the button leaves.
  local context = contextWith {}
  context.hidden = { DeleteSpellButton = true }
  context.fills = {
    -- SpellIcons::updateWidgets, apps/openmw/mwgui/spellicons.cpp: one icon of 16 pixels for
    -- each effect at work on the player, side by side.
    EffectsBox = function(props)
      local icons, seen = {}, {}
      for _, effect in pairs(types.Actor.activeEffects(self)) do
        if not seen[effect.id] then
          seen[effect.id] = true
          icons[#icons + 1] = {
            type = UiType.Image,
            props = {
              resource = textures.create { path = core.magic.effects.records[effect.id].icon },
              position = UtilVector2(#icons * 16, 2),
              size = UtilVector2(16, 16),
            },
          }
        end
      end
      return { type = UiType.Widget, props = props, content = UiContent(icons) }
    end,
    SpellView = spells,
    FilterEdit = function(props)
      props.autoSize = false
      return kit.row {
        props = props,
        children = {
          kit.textInput { props = { size = UtilVector2(0, props.size.y) }, external = { grow = 1 } },
          blank(3, 0),
          kit.button { label = resolveTags '#{sDelete}' },
        },
      }
    end,
  }

  return captionedWindow(root, 'spells', title, {
    body(reconstructChildren(root.widgets, declared, context, false)),
  })
end

-- DialogueWindow, apps/openmw/mwgui/dialogue.cpp.
---@param entry H3UI.ParityManifestEntry
---@return openmw.ui.Layout
local function dialogueWindow(entry)
  local root = rootOf 'dialogue_window'
  local _, size = windowRect 'dialogue'
  local declared, client = clientSizes(root, size)
  local actor = targetOf(entry)
  local record = Assert(types.NPC.record(actor), 'The actor has no NPC record')
  local list = childNamed(root, 'TopicsList')
  local lineHeight = Engine.lineHeight

  -- DialogueWindow::updateTopicsPane: what the actor offers, in this order, and a rule. The
  -- topics the player may raise follow it in the game; Lua is not told which those are.
  local offered = record.servicesOffered
  local services = { '#{sPersuasion}' }
  local goods = false
  for _, name in
    next,
    {
      'Weapon',
      'Armor',
      'Clothing',
      'Books',
      'Ingredients',
      'Picks',
      'Probes',
      'Lights',
      'Apparatus',
      'RepairItem',
      'Misc',
      'Potions',
      'MagicItems',
    }
  do
    goods = goods or offered[name]
  end
  if goods then services[#services + 1] = '#{sBarter}' end
  if offered.Spells then services[#services + 1] = '#{sSpells}' end
  if offered.Travel then services[#services + 1] = '#{sTravel}' end
  if offered.Spellmaking then services[#services + 1] = '#{sSpellmakingMenuTitle}' end
  if offered.Enchanting then services[#services + 1] = '#{sEnchanting}' end
  if offered.Training then services[#services + 1] = '#{sServiceTrainingTitle}' end
  if offered.Repair then services[#services + 1] = '#{sRepair}' end

  -- MWList::redraw, components/widgets/list.cpp, in the MW_SimpleList skin: a thin frame, the
  -- lines three pixels inside it, each as tall as its text and two pixels more.
  local function topics(props)
    local listSize = stretched(list, declared, client)
    local lines = {}
    for index = 1, #services do
      lines[index] =
        centredLine(resolveTags(services[index]), 2, (index - 1) * lineHeight, lineHeight)
    end
    lines[#lines + 1] = rule(2, #services * lineHeight, listSize.x - 6 - 4)
    return boxed(props, {
      kit.scroll {
        props = { position = UtilVector2(3, 3), size = listSize - UtilVector2(6, 6) },
        contentSize = (#services + 1) * lineHeight,
        children = lines,
      },
    })
  end

  local disposition = types.NPC.getDisposition(actor, self)
  local context = contextWith {}
  context.hidden = { VScroll = true }
  context.fills = {
    History = function(props) return { type = UiType.Widget, props = props } end,
    TopicsList = topics,
    Disposition = function(props)
      return statBar(
        props,
        { current = disposition, base = 100, modifier = 0 },
        Engine.barColours.magic,
        ProgressNudge
      )
    end,
  }

  return captionedWindow(root, 'dialogue', record.name, {
    body(reconstructChildren(root.widgets, declared, context, false)),
  })
end

---@param entry H3UI.ParityManifestEntry
---@return openmw.ui.Layout
local function messagebox(entry)
  local root = rootOf 'messagebox'
  local message = root.widgets[1]
  local horizontal = textAlignment(property(message, 'TextAlign'))
  local padding = ToNumber(property(root, 'Padding')) or 0
  local width = message.position[3]

  -- AutoSizedEditBox::getRequestedSize, components/widgets/box.cpp: the declared width and the
  -- text's height. A Text widget sizes to its text both ways, so a blank holds the width.
  return dialogSurface(
    root,
    {
      kit.column {
        props = { arrange = UiAlignment.Center },
        children = {
          blank(width, 0),
          kit.text {
            text = entry.opens.text,
            props = {
              autoSize = true,
              multiline = true,
              wordWrap = true,
              size = UtilVector2(width, 0),
              textAlignH = horizontal,
            },
          },
        },
      },
    },
    padding,
    {
      relativePosition = UtilVector2(0.5, 1),
      anchor = UtilVector2(0.5, 1),
      position = UtilVector2(0, -Engine.messageBottomPadding),
    }
  )
end

---@param layoutName string
---@return H3UI.ParityReconstruction
local function interactiveMessage(layoutName)
  ---@param entry H3UI.ParityManifestEntry
  ---@return openmw.ui.Layout
  return function(entry)
    local root = rootOf(layoutName)
    local margins = frameMargins(root.skin)
    local padding = Engine.interactivePadding

    return fittedDialog(root, {
      blank(0, margins[2] + padding),
      kit.text {
        text = entry.opens.text,
        props = {
          autoSize = true,
          multiline = true,
          wordWrap = true,
          size = UtilVector2(Engine.interactiveTextWidth, 0),
          textAlignH = UiAlignment.Center,
        },
      },
      blank(0, padding),
      kit.row { gap = padding, children = { kit.button { label = resolveTags '#{Interface:OK}' } } },
      blank(0, padding + margins[4] - margins[2]),
    }, margins[1] + Engine.interactiveWidthPaddings * padding / 2)
  end
end

---@return openmw.ui.Layout
local function confirmationDialog()
  local root = rootOf 'confirmation_dialog'
  local context = contextWith { Message = '#{OMWEngine:QuitGameConfirmation}' }
  local message, buttons = root.widgets[1], root.widgets[2]
  local margins = frameMargins(root.skin)
  local horizontal = textAlignment(property(message, 'TextAlign'))

  -- The message keeps its declared top. The button box keeps its height and, aligned to the
  -- bottom, its distance to the client area's lower edge; the engine's height leaves the rest
  -- between the two. The width follows the message alone.
  local top = margins[2] + message.position[2]
  local clientHeight = root.position[4] - margins[4]
  local boxHeight = buttons.position[4]
  local bottom = clientHeight - buttons.position[2] - boxHeight + margins[4] - margins[2]
  local between = Engine.confirmationHeightMargin - top - boxHeight - bottom

  local buttonRow = reconstruct(buttons.widgets[1], NoGrowth, context, true)
  buttonRow.props.relativePosition = UtilVector2(0.5, 0)
  buttonRow.props.anchor = UtilVector2(0.5, 0)

  return fittedDialog(root, {
    blank(0, top),
    kit.text {
      text = resolveTags(context.texts.Message),
      props = { autoSize = true, multiline = true, wordWrap = true, textAlignH = horizontal },
    },
    blank(0, between),
    {
      type = UiType.Widget,
      external = { stretch = 1 },
      props = { size = UtilVector2(0, boxHeight) },
      content = UiContent { buttonRow },
    },
    blank(0, bottom),
  }, Engine.confirmationWidthMargin / 2)
end

---@return openmw.ui.Layout
local function countWindow()
  local root = rootOf 'count_window'
  local record = types.Ingredient.record(CountItem)
  local context = contextWith({
    LabelText = '#{sTake}',
    ItemText = record and record.name or CountItem,
    ItemEdit = StrFormat('%d', CountItemCount),
  }, UtilVector2(Engine.countWidth - root.position[3], 0))
  context.sliderRange = CountItemCount
  context.sliderValue = CountItemCount - 1

  return fixedDialog(root, UtilVector2(Engine.countWidth, root.position[4]), context)
end

---@return openmw.ui.Layout
local function textInputDialog()
  local root = rootOf 'text_input'
  local record = Assert(types.NPC.record(self.object), 'The player has no NPC record')
  local context = contextWith { LabelT = '#{sName}', TextEdit = record.name }

  return fixedDialog(root, UtilVector2(root.position[3], root.position[4]), context)
end

---@param stat openmw.types.DynamicStat
---@return boolean
local function isFull(stat) return stat.current >= stat.base + stat.modifier end

---@return openmw.ui.Layout
local function waitDialog()
  local root = rootOf 'wait_dialog'
  -- WaitDialog::onOpen, apps/openmw/mwgui/waitdialog.cpp: the day of the month, the month, the
  -- days passed (the game time's whole days), and the hour on a 12-hour clock.
  local now = GetGameTime()
  local date = calendar.formatGameTime('*t', now)
  local halfDay = date.hour >= 12 and '#{Calendar:pm}' or '#{Calendar:am}'
  local clockHour = date.hour % 12 == 0 and 12 or date.hour % 12
  local monthName = L10n 'Calendar'(StrFormat('month%d', date.month))
  local daysPassed = MathFloor(now / 86400)

  -- WaitDialog::setCanRest: where sleeping is not allowed the player can only wait, and the
  -- button that rests until healed shows only to a hurt player who can sleep.
  local canRest = not self.cell:hasTag 'NoSleep'
  local dynamic = types.Actor.stats.dynamic
  local health = dynamic.health(self) --[[@as openmw.types.DynamicStat]]
  local magicka = dynamic.magicka(self) --[[@as openmw.types.DynamicStat]]
  local healed = isFull(health) and isFull(magicka)

  local context = contextWith {
    DateTimeText = StrFormat(
      '%d %s (#{Calendar:day} %d) %d %s',
      date.day,
      monthName,
      daysPassed,
      clockHour,
      halfDay
    ),
    RestText = canRest and '#{sRestMenu3}' or '#{sRestIllegal}',
    HourText = '1 #{sRestMenu2}',
    WaitButton = canRest and '#{sRest}' or '#{sWait}',
  }
  context.hidden = { UntilHealedButton = not canRest or healed }
  context.sliderRange = 24

  local margins = frameMargins(root.skin)
  local padding = ToNumber(property(root, 'Padding')) or 0
  local spacing = ToNumber(property(root, 'Spacing')) or 0
  local children = { blank(0, margins[2] + padding - spacing) }
  local widgets = reconstructChildren(root.widgets, NoGrowth, context, true)
  for index = 1, #widgets do
    children[#children + 1] = widgets[index]
  end
  children[#children + 1] = blank(0, padding + margins[4] - margins[2] - spacing)

  return fittedDialog(root, children, margins[1] + padding, spacing)
end

---@return openmw.ui.Layout
local function infobox()
  local root = rootOf 'infobox'
  local margins = frameMargins(root.skin)
  local buttonMargin, mainMargin = Engine.infoButtonMargin, Engine.infoMainMargin
  local labels = { 'sClassChoiceMenu1', 'sClassChoiceMenu2', 'sClassChoiceMenu3', 'sBack' }

  -- InfoBoxDialog::fitToText: a button is its text plus what its skin keeps around the text.
  local buttonSkin = Metrics.skins.MW_Button
  local textInset = (buttonSkin.size[1] - buttonSkin.basis[1].offset[3]) / 2

  -- InfoBoxDialog::layoutVertically sets the window's own size, frame included, so the frame
  -- comes out of the main margin on the far sides.
  local children = { blank(0, margins[2] + mainMargin) }
  for index = 1, #labels do
    children[#children + 1] = kit.button { label = resolveTag(labels[index]), padding = textInset }
  end
  children[#children + 1] = blank(0, mainMargin - (margins[4] - margins[2]))

  return fittedDialog(root, children, mainMargin + buttonMargin, buttonMargin)
end

-- A reconstruction built from the bare components, or from a scope's when one is given: the
-- window is then live, and hooks says what moving it and dropping an item in it do. The bare
-- components are put back whether or not the build fails.
---@param build fun(entry: H3UI.ParityManifestEntry): openmw.ui.Layout
---@return H3UI.ParityReconstruction
local function built(build)
  return function(entry, scope, hooks)
    kit, live = scope or Bare, hooks
    -- A window about an object raises when none is near the player.
    local ok, result = pcall(build, entry)
    kit, live = Bare, nil
    if not ok then error(result, 0) end

    return result
  end
end

---@type table<string, H3UI.ParityReconstruction>
return {
  confirmation_dialog = built(confirmationDialog),
  count_window = built(countWindow),
  infobox = built(infobox),
  interactive_messagebox = built(interactiveMessage 'interactive_messagebox'),
  container_window = built(containerWindow),
  dialogue_window = built(dialogueWindow),
  inventory_window = built(inventoryWindow),
  messagebox = built(messagebox),
  spell_window = built(spellWindow),
  stats_window = built(statsWindow),
  text_input = built(textInputDialog),
  wait_dialog = built(waitDialog),
}
