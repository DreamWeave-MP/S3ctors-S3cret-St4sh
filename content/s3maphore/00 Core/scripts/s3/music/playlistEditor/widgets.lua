---@module 'doc.s3maphoreTypes'
---@omw-context player

---The pieces every page of the playlist editor is laid out with.

local openmwUi = require 'openmw.ui'
local util = require 'openmw.util'

local Text = require 'scripts.s3.music.text'

local MathCeil, MathMax, StrByte, StrFormat, StrGmatch, TableRemove, ToNumber =
  math.ceil, math.max, string.byte, string.format, string.gmatch, table.remove, tonumber

local UiAlignment, UtilVector2 = openmwUi.ALIGNMENT, util.vector2

local Gap, LineHeight = 8, 26
local CardPadding, FieldPadding = 10, 3
-- The two arrows of a selector, with what is beside them.
local ArrowsWidth = 64

-- How wide the game's font draws each character from the space to the tilde, in hundredths of the
-- text size. The engine does not say how wide a text is or how many lines it wraps to.
local CharacterWidths = {}
do
  local byte = StrByte ' '
  for width in
    StrGmatch(
      [[
  43 23 37 57 55 78 74 18 40 40 49 58 27 36 24 35
  50 50 50 50 50 50 50 50 50 50 25 28 61 60 61 40
  84 73 72 69 72 71 55 78 77 51 45 70 72 89 94 85
  77 85 85 67 72 77 71 116 66 64 66 34 37 34 47 54
  21 49 53 43 55 43 34 54 58 34 33 54 28 81 56 51
  53 59 46 42 43 51 52 85 55 52 52 37 30 40 54
]],
      '%d+'
    )
  do
    CharacterWidths[byte] = ToNumber(width)
    byte = byte + 1
  end
end
-- A letter outside ASCII counts once, by its first byte.
local OtherWidth, FirstContinuation, FirstLead = 60, 128, 192

local Widgets = {
  Gap = Gap,
  LineHeight = LineHeight,
  -- Between the rows of a list to pick from.
  ListGap = 6,
  -- How dark the name is of what the player disabled.
  DisabledAlpha = 0.6,
  -- What a scroll bar takes from the width of what it scrolls.
  ScrollBarSpace = 20,
}

---@param ui H3UI.Scope
---@param options S3maphorePlaylistEditorLineOptions
---@return openmw.ui.Layout
function Widgets.line(ui, options)
  return ui.row {
    name = options.name,
    props = {
      autoSize = false,
      size = UtilVector2(options.width, options.height or LineHeight),
      align = options.centered and UiAlignment.Center or nil,
      arrange = UiAlignment.Center,
    },
    gap = Gap,
    children = options.children,
  }
end

---@param text string
---@return number
local function widthOf(text)
  local width = 0
  for index = 1, #text do
    local byte = StrByte(text, index)
    if byte < FirstContinuation or byte >= FirstLead then
      width = width + (CharacterWidths[byte] or OtherWidth)
    end
  end
  return width
end

---How many lines a text takes when the engine wraps it to a width.
---@param text string
---@param width number
---@param textSize number
---@return integer
function Widgets.lineCount(text, width, textSize)
  local room = 100 * width / textSize
  local lines, used = 1, 0
  for word, space in StrGmatch(text, '(%S+)(%s*)') do
    local length = widthOf(word)
    if used > 0 and used + length > room then
      lines, used = lines + 1, 0
    end
    if length > room then
      local extra = MathCeil(length / room) - 1
      lines, length = lines + extra, length - extra * room
    end
    used = used + length + widthOf(space)
  end
  return lines
end

---A framed text to select and copy. What is typed into it is taken out again: the engine's own
---read-only text cannot be selected.
---@param ui H3UI.Scope
---@param options S3maphorePlaylistEditorCopyTextOptions
---@return openmw.ui.Element
function Widgets.copyText(ui, options)
  local size, padding = options.size, options.multiline and 4 or FieldPadding
  local element = ui.isolate(
    ---@param scope H3UI.Scope
    ---@return openmw.ui.Layout
    function(scope)
      return scope.box {
        name = options.name,
        padding = padding,
        props = { position = options.position, size = size },
        children = {
          scope.textInput {
            name = 'text',
            text = options.text,
            props = {
              autoSize = false,
              multiline = options.multiline,
              size = UtilVector2(size.x - 2 * padding, size.y - 2 * padding),
              textAlignV = options.multiline and UiAlignment.Start or nil,
            },
            ---@param value string
            ---@param layout openmw.ui.Layout
            ---@return nil
            onChange = function(value, layout)
              if value == options.text then return end
              layout.props.text = options.text
              scope.invalidate()
            end,
          },
        },
      }
    end
  )
  return element
end

---The size the player set for text, which the theme gives every one.
---@param ui H3UI|H3UI.Scope
---@return number
function Widgets.textSize(ui) return ui.text({ text = '' }).props.textSize end

---Whether a text fits on one line.
---@param ui H3UI.Scope
---@param text string
---@param width number
---@return boolean
function Widgets.fits(ui, text, width)
  return MathCeil(widthOf(text) * Widgets.textSize(ui) / 100) <= width
end

---Gives a button the width of the longest label it can have, so that what is beside it stays put when
---the label changes.
---@param ui H3UI.Scope
---@param labels string[]
---@return table labelProps
function Widgets.widestLabel(ui, labels)
  local widest, textSize = 0, Widgets.textSize(ui)
  for index = 1, #labels do
    widest = MathMax(widest, widthOf(labels[index]))
  end
  return {
    autoSize = false,
    size = UtilVector2(MathCeil(widest * textSize / 100) + 4, textSize),
    textAlignH = UiAlignment.Center,
  }
end

---A value between two arrows, which go round at the ends. The value has the width of the longest, so
---the arrows stay where they are.
---@param ui H3UI.Scope
---@param options S3maphorePlaylistEditorSelectorOptions
---@return openmw.ui.Layout
---@return number height
function Widgets.selector(ui, options)
  local widest = 0
  for index = 1, #options.items do
    widest = MathMax(widest, widthOf(options.items[index]))
  end

  local textSize = Widgets.textSize(ui)
  local width, height = MathCeil(widest * textSize / 100) + 2 * Gap, LineHeight
  local room = options.width and options.width - ArrowsWidth or width
  local isWrapped = room < width
  if isWrapped then
    width, height = room, MathMax(LineHeight, 2 * textSize)
  end

  local selector = ui.selector {
    name = options.name,
    items = options.items,
    selected = options.selected,
    onSelect = options.onSelect,
    events = options.events,
    wrap = true,
    labelProps = {
      autoSize = false,
      multiline = isWrapped,
      size = UtilVector2(width, height),
      wordWrap = isWrapped,
    },
  }
  return selector, height
end

---Lines and the cards around them, from top to bottom, in a scroll container. A card is a thin frame
---that holds what is added until it is closed, other cards too. Every line is placed on the container
---itself, so focus can scroll to one however deep its card is.
---@param ui H3UI.Scope
---@param size openmw.util.Vector2
---@return S3maphorePlaylistEditorSheet
function Widgets.sheet(ui, size)
  local sheet = {}

  local frames, lines = {}, {}
  ---@type S3maphorePlaylistEditorOpenCard[]
  local cards = {}
  local bottom, started = 0, false

  -- Where a line starts, how much of the page is left beside it, and the room between two. Both sides
  -- keep the room the scroll bar takes on one, so that what is between them is in the middle.
  local left, width, gap = Widgets.ScrollBarSpace, size.x - 2 * Widgets.ScrollBarSpace, Gap

  ---Where the next thing goes: a gap below the last, or right at the top of a card.
  ---@return number
  local function nextTop()
    if started then bottom = bottom + gap end
    started = true
    return bottom
  end

  ---The width a line has here.
  ---@return number
  function sheet.width() return width end

  ---How far down the next thing goes.
  ---@return number
  function sheet.bottom() return started and bottom + gap or bottom end

  ---A centered line is centered on the page, not on what the scroll bar leaves of it.
  ---@param name string
  ---@param children openmw.ui.LayoutOrElement[]
  ---@param centered? boolean
  ---@param height? number For children that are taller than a line.
  ---@return nil
  function sheet.line(name, children, centered, height)
    height = MathMax(height or 0, LineHeight)
    local layout = Widgets.line(ui, {
      name = name,
      width = centered and size.x or width,
      height = height,
      centered = centered,
      children = children,
    })
    layout.props.position = UtilVector2(centered and 0 or left, nextTop())
    lines[#lines + 1] = layout
    bottom = bottom + height
  end

  ---Text over as many lines as it needs.
  ---@param name string
  ---@param text string
  ---@param tone? string
  ---@return nil
  function sheet.paragraph(name, text, tone)
    local textSize = Widgets.textSize(ui)
    local height = Widgets.lineCount(text, width, textSize) * textSize
    lines[#lines + 1] = ui.text {
      name = name,
      text = text,
      tone = tone,
      props = {
        autoSize = false,
        multiline = true,
        position = UtilVector2(left, nextTop()),
        size = UtilVector2(width, height),
        wordWrap = true,
      },
    }
    bottom = bottom + height
  end

  ---@param name string
  ---@param text string
  ---@return nil
  function sheet.copyText(name, text)
    lines[#lines + 1] = Widgets.copyText(ui, {
      name = name,
      text = text,
      position = UtilVector2(left, nextTop()),
      size = UtilVector2(width, LineHeight),
    })
    bottom = bottom + LineHeight
  end

  ---@param indent? number How far the card is set in from the lines around it.
  ---@param lineGap? number The room between its lines.
  ---@return nil
  function sheet.open(indent, lineGap)
    local top = nextTop()
    cards[#cards + 1] = { gap = gap, left = left, top = top, width = width }
    left, width = left + (indent or 0) + CardPadding, width - (indent or 0) - 2 * CardPadding
    gap = lineGap or gap
    bottom, started = top + CardPadding, false
  end

  ---@return nil
  function sheet.close()
    local card = TableRemove(cards)
    bottom, started = bottom + CardPadding, true
    frames[#frames + 1] = ui.box {
      name = 'card',
      padding = 0,
      props = {
        position = UtilVector2(left - CardPadding, card.top),
        size = UtilVector2(width + 2 * CardPadding, bottom - card.top),
        ignorePointerEvents = true,
      },
      children = {},
    }
    gap, left, width = card.gap, card.left, card.width
  end

  ---@param options S3maphorePlaylistEditorSheetOptions
  ---@return openmw.ui.Layout
  function sheet.build(options)
    -- The frames go first, so that they are drawn beneath the lines.
    local children = frames
    for index = 1, #lines do
      children[#children + 1] = lines[index]
    end

    return ui.scroll {
      name = options.name,
      contentSize = MathMax(bottom, 1),
      offset = options.offset,
      onScroll = options.onScroll,
      step = 2 * (LineHeight + Gap),
      props = { size = size },
      children = children,
    }
  end

  return sheet
end

---A line of text in the middle of the page.
---@param ui H3UI.Scope
---@param text string
---@param width number
---@return openmw.ui.Layout
function Widgets.caption(ui, text, width)
  return Widgets.line(ui, {
    name = 'caption',
    width = width,
    centered = true,
    children = { ui.text { text = text } },
  })
end

---Text cut off at a width, so a long name cannot push what follows it off the line.
---@param ui H3UI.Scope
---@param text string
---@param width number
---@param tone? string
---@return openmw.ui.Layout
function Widgets.clipped(ui, text, width, tone)
  return ui.column {
    props = {
      autoSize = false,
      size = UtilVector2(width, LineHeight),
      align = UiAlignment.Center,
    },
    children = { ui.text { text = text, tone = tone } },
  }
end

---The name of something, that says more while the pointer is on it.
---@param ui H3UI.Scope
---@param text string
---@param width number
---@param events table<string, openmw.async.Callback>
---@return openmw.ui.Layout
function Widgets.helped(ui, text, width, events)
  return ui.text {
    text = text,
    props = { autoSize = false, size = UtilVector2(width, Widgets.textSize(ui)) },
    events = events,
  }
end

---Text in the middle of a fixed width, so that what is beside it stays put when it changes.
---@param ui H3UI.Scope
---@param text string
---@param width number
---@return openmw.ui.Layout
function Widgets.centeredText(ui, text, width)
  return ui.column {
    props = {
      autoSize = false,
      size = UtilVector2(width, LineHeight),
      align = UiAlignment.Center,
      arrange = UiAlignment.Center,
    },
    children = { ui.text { text = text } },
  }
end

---A button that starts listening to something, or stops it.
---@param ui H3UI.Scope
---@param options S3maphorePlaylistEditorListenOptions
---@return openmw.ui.Layout
function Widgets.listen(ui, options)
  return Widgets.action(ui, {
    name = 'listen',
    label = Text(options.listening and 'StopListening' or 'Listen'),
    labels = { Text 'Listen', Text 'StopListening' },
    enabled = options.enabled,
    onActivate = options.onActivate,
  })
end

---A switch for what is on or off, as wide as the longer of the two.
---@param ui H3UI.Scope
---@param options S3maphorePlaylistEditorSwitchOptions
---@return openmw.ui.Layout
function Widgets.switch(ui, options)
  local on, off = Text 'Status_On', Text 'Status_Off'
  return ui.toggle {
    name = options.name,
    label = options.label,
    labelProps = Widgets.widestLabel(ui, {
      StrFormat('%s: %s', options.label, on),
      StrFormat('%s: %s', options.label, off),
    }),
    onLabel = on,
    offLabel = off,
    value = options.value,
    onChange = options.onChange,
  }
end

---A small button. One that is not enabled is dimmed, does nothing and is passed over by focus.
---@param ui H3UI.Scope
---@param options S3maphorePlaylistEditorActionOptions
---@return openmw.ui.Layout
function Widgets.action(ui, options)
  local enabled = options.enabled ~= false
  local labelProps = options.labels and Widgets.widestLabel(ui, options.labels) or {}
  if not enabled then labelProps.alpha = 0.4 end
  return ui.button {
    name = options.name,
    label = options.label,
    labelProps = labelProps,
    tone = enabled and options.tone or not enabled and 'muted' or nil,
    disabled = not enabled,
    ---@return boolean
    onActivate = enabled and function()
      options.onActivate()
      return true
    end or nil,
  }
end

---A framed text field, and beside it the reason what was typed cannot be used. The reason has an
---Element of its own: redrawing the field's would put the caret back at the end while typing.
---@param ui H3UI.Scope
---@param options S3maphorePlaylistEditorTextFieldOptions
---@return openmw.ui.Layout field
---@return openmw.ui.Element problem
function Widgets.textField(ui, options)
  local message
  local problem, problemUi = ui.isolate(
    ---@param scope H3UI.Scope
    ---@return openmw.ui.Layout
    function(scope)
      message = scope.text { text = options.problem or '', tone = 'negative' }
      return scope.column {
        props = {
          autoSize = false,
          size = UtilVector2(options.problemWidth, LineHeight),
          align = UiAlignment.Center,
          arrange = options.centered and UiAlignment.Center or nil,
        },
        children = { message },
      }
    end
  )

  local height = options.height or LineHeight
  local field = ui.box {
    name = options.name,
    padding = FieldPadding,
    props = { size = UtilVector2(options.width, height) },
    children = {
      ui.textInput {
        name = 'input',
        text = options.value,
        props = {
          autoSize = false,
          multiline = options.multiline,
          size = UtilVector2(options.width - 2 * FieldPadding, height - 2 * FieldPadding),
          textAlignV = options.multiline and UiAlignment.Start or nil,
          wordWrap = options.multiline,
        },
        ---@param value string
        ---@return nil
        onChange = function(value)
          local reason = options.onChange(value) or ''
          if message.props.text == reason then return end
          message.props.text = reason
          problemUi.invalidate()
        end,
      },
    },
  }

  return field, problem
end

return Widgets
