---@omw-context menu|player

---H3 UI scrolling container: a fixed viewport over content longer than it, with a scroll bar.
---@module 'scripts.h3.components.scroll'

local ui = require 'openmw.ui'
local util = require 'openmw.util'

local appearance = require 'scripts.h3.ui.appearance'
local chrome = require 'scripts.h3.ui.chrome'
local eventHandlers = require 'scripts.h3.components.eventHandlers'
local textures = require 'scripts.h3.ui.textures'

local Assert, MathFloor, MathMax, MathMin, Next, SetMetatable, Type =
  assert, math.floor, math.max, math.min, next, setmetatable, type

local ColorRGB, UiContent, UiType, UtilClamp, UtilVector2 =
  util.color.rgb, ui.content, ui.TYPE, util.clamp, util.vector2

local EmptyOptions, EmptyContent = {}, {}

local WhiteTexture = textures.create { path = 'white' }

local ThumbColor = ColorRGB(0.65, 0.52, 0.25)

-- The bar is as thick as the chrome's arrow art. The thumb sits inside the track's thin frame.
local BarThickness, BarGap, TrackInset, MinimumThumb, DefaultStep = 16, 2, 2, 8, 36

---@type table<openmw.ui.Layout, H3.ScrollController>
local Controllers = SetMetatable({}, { __mode = 'k' })

---@param source? table
---@return table
local function copy(source)
  local result = {}
  if source then
    for key, value in Next, source do
      result[key] = value
    end
  end
  return result
end

---Thumb length and position for a view over content, in track pixels.
---@param viewLength number
---@param contentLength number
---@param offset number
---@param trackLength number
---@return number thumbLength
---@return number thumbPosition
---@return number maxOffset
local function thumbMetrics(viewLength, contentLength, offset, trackLength)
  local maxOffset = MathMax(contentLength - viewLength, 0)
  if maxOffset == 0 or trackLength <= 0 then return 0, 0, maxOffset end

  local thumbLength = MathFloor(trackLength * viewLength / contentLength + 0.5)
  thumbLength = MathMin(MathMax(thumbLength, MinimumThumb), trackLength)

  local travel = trackLength - thumbLength
  return thumbLength, MathFloor(travel * offset / maxOffset + 0.5), maxOffset
end

---Build a scrolling container.
---Allocates fresh layout, props and content tables. The caller's children go into a content widget
---that is moved under a fixed viewport; `contentSize` is its length along the scroll direction,
---because Lua cannot measure a laid-out widget.
---@param options? H3.ScrollOptions
---@return openmw.ui.Layout
local function scroll(options)
  options = options or EmptyOptions

  local direction = options.direction or 'vertical'
  Assert(
    direction == 'vertical' or direction == 'horizontal',
    'H3 scroll direction must be vertical or horizontal'
  )
  local vertical = direction == 'vertical'

  local props = copy(options.props)
  local size = props.size
  Assert(size and size.x > 0 and size.y > 0, 'H3 scroll requires props.size in pixels')
  Assert(not props.relativeSize, 'H3 scroll cannot be relatively sized: give props.size in pixels')

  local contentLength = options.contentSize
  Assert(
    Type(contentLength) == 'number' and contentLength >= 0,
    'H3 scroll requires contentSize, the length of the content along the scroll direction'
  )

  local step = options.step or DefaultStep
  Assert(Type(step) == 'number' and step > 0, 'H3 scroll step must be positive')

  local onScroll = options.onScroll

  local viewLength = vertical and size.y or size.x
  local breadth = (vertical and size.x or size.y) - BarThickness - BarGap
  Assert(breadth > 0, 'H3 scroll is too narrow for its scroll bar')
  local trackLength = MathMax(viewLength - 2 * BarThickness - 2 * TrackInset, 0)

  ---@param along number
  ---@param across number
  ---@return openmw.util.Vector2
  local function vector(along, across)
    if vertical then return UtilVector2(across, along) end
    return UtilVector2(along, across)
  end

  local offset = 0
  local thumbLength, thumbPosition, maxOffset = 0, 0, 0

  local tint = appearance.token 'color.chromeBorder'
  local alpha = appearance.token 'transparency.chrome'
  local ButtonSize = UtilVector2(BarThickness, BarThickness)

  local contentLayout = {
    type = UiType.Widget,
    name = 'h3ui_scroll_content',
    props = {},
    content = UiContent(options.content or options.children or EmptyContent),
  }

  local viewportProps = copy(options.viewportProps)
  viewportProps.size = vector(viewLength, breadth)
  local viewport = {
    type = UiType.Widget,
    name = 'h3ui_scroll_viewport',
    props = viewportProps,
    content = UiContent { contentLayout },
  }

  ---@param overrides? table
  ---@param art string
  ---@param along number
  ---@return openmw.ui.Layout
  local function arrowButton(overrides, art, along)
    local buttonProps = copy(overrides)
    buttonProps.resource = buttonProps.resource or chrome.texture(appearance.chrome(art))
    buttonProps.color = buttonProps.color or tint
    buttonProps.alpha = buttonProps.alpha or alpha
    buttonProps.position = vector(along, 0)
    buttonProps.size = ButtonSize
    return { type = UiType.Image, props = buttonProps }
  end

  local buttonStart =
    arrowButton(options.buttonStartProps, vertical and 'scroll.up' or 'scroll.left', 0)
  local buttonEnd = arrowButton(
    options.buttonEndProps,
    vertical and 'scroll.down' or 'scroll.right',
    viewLength - BarThickness
  )

  local trackProps = copy(options.trackProps)
  trackProps.position = vector(BarThickness, 0)
  trackProps.size = vector(MathMax(viewLength - 2 * BarThickness, 0), BarThickness)
  local track = chrome.frame {
    skin = appearance.chrome 'frame.thin',
    name = 'h3ui_scroll_track',
    props = trackProps,
    tint = tint,
    alpha = alpha,
  }

  local thumbProps = copy(options.thumbProps)
  thumbProps.resource = thumbProps.resource or WhiteTexture
  thumbProps.color = thumbProps.color or appearance.token 'color.accent' or ThumbColor
  local thumb = { type = UiType.Image, name = 'h3ui_scroll_thumb', props = thumbProps }

  local bar = {
    type = UiType.Widget,
    name = 'h3ui_scroll_bar',
    props = { position = vector(0, breadth + BarGap), size = vector(viewLength, BarThickness) },
    content = UiContent { buttonStart, track, thumb, buttonEnd },
  }

  ---@return nil
  local function apply()
    thumbLength, thumbPosition, maxOffset =
      thumbMetrics(viewLength, contentLength, offset, trackLength)

    contentLayout.props.position = vector(-offset, 0)
    contentLayout.props.size = vector(MathMax(contentLength, viewLength), breadth)

    bar.props.visible = maxOffset > 0
    thumbProps.visible = thumbLength > 0
    thumbProps.position = vector(BarThickness + TrackInset + thumbPosition, TrackInset)
    thumbProps.size = vector(thumbLength, BarThickness - 2 * TrackInset)
  end

  ---@param nextOffset number
  ---@return boolean moved
  local function scrollTo(nextOffset)
    nextOffset = MathFloor(UtilClamp(nextOffset, 0, maxOffset) + 0.5)
    if nextOffset == offset then return false end

    offset = nextOffset
    apply()
    if onScroll then onScroll(offset) end
    return true
  end

  apply()
  offset = MathFloor(UtilClamp(options.offset or 0, 0, maxOffset) + 0.5)
  apply()

  ---@param point openmw.util.Vector2
  ---@return number
  local function along(point)
    if vertical then return point.y end
    return point.x
  end

  -- The engine hands an event to the parent only when a handler returns true. A wheel turn that
  -- cannot move this container any further is handed on, so an outer container takes it.
  local events = copy(options.events)
  eventHandlers.add(
    events,
    'mouseWheel',
    ---@param event? { delta: number|openmw.util.Vector2 }
    ---@return boolean?
    function(event)
      if not event then return end

      local delta = event.delta
      if Type(delta) ~= 'number' then
        delta = (not vertical and delta.x ~= 0) and delta.x or delta.y
      end
      if delta == 0 then return true end

      if not scrollTo(offset - (delta > 0 and step or -step)) then return true end
    end
  )

  ---@param direction number
  ---@return table
  local function stepEvents(direction)
    local result = {}
    eventHandlers.add(
      result,
      'mousePress',
      ---@param event? openmw.ui.MouseEvent
      ---@return nil
      function(event)
        if event and event.button == 1 then scrollTo(offset + direction * step) end
      end
    )
    return result
  end

  buttonStart.events = stepEvents(-1)
  buttonEnd.events = stepEvents(1)

  -- A press on the track beside the thumb moves one viewport towards the pointer.
  local trackEvents = {}
  eventHandlers.add(
    trackEvents,
    'mousePress',
    ---@param event? openmw.ui.MouseEvent
    ---@return nil
    function(event)
      if not event or event.button ~= 1 then return end

      local at = along(event.offset) - TrackInset
      if at < thumbPosition then
        scrollTo(offset - viewLength)
      elseif at >= thumbPosition + thumbLength then
        scrollTo(offset + viewLength)
      end
    end
  )
  track.events = trackEvents

  -- The engine keeps sending moves to the pressed widget while the button is held, wherever the
  -- pointer goes, so the drag is measured from the press in screen pixels and does not end when
  -- the pointer leaves the thumb.
  local dragStart, dragOffset
  local thumbEvents = {}
  eventHandlers.add(
    thumbEvents,
    'mousePress',
    ---@param event? openmw.ui.MouseEvent
    ---@return nil
    function(event)
      if not event or event.button ~= 1 then return end

      dragStart, dragOffset = along(event.position), offset
    end
  )
  eventHandlers.add(
    thumbEvents,
    'mouseMove',
    ---@param event? openmw.ui.MouseEvent
    ---@return nil
    function(event)
      if not dragStart or not event then return end

      if event.button ~= 1 then
        dragStart = nil
        return
      end

      local travel = trackLength - thumbLength
      if travel <= 0 then return end

      scrollTo(dragOffset + (along(event.position) - dragStart) * maxOffset / travel)
    end
  )
  eventHandlers.add(
    thumbEvents,
    'mouseRelease',
    ---@return nil
    function() dragStart = nil end
  )
  thumb.events = thumbEvents

  local layout = {
    type = UiType.Widget,
    name = options.name,
    props = props,
    external = options.external and copy(options.external) or nil,
    events = events,
    userData = options.userData,
    template = options.template,
    content = UiContent { viewport, bar },
  }

  Controllers[layout] = {
    content = contentLayout,
    horizontal = direction == 'horizontal',
    offset = function() return offset end,
    maxOffset = function() return maxOffset end,
    scrollTo = scrollTo,
    reveal = function(start, length)
      if start < offset then return scrollTo(start) end
      if start + length > offset + viewLength then
        -- Something longer than the viewport shows its start.
        return scrollTo(MathMin(start, start + length - viewLength))
      end
      return false
    end,
    setContentSize = function(nextLength)
      Assert(
        Type(nextLength) == 'number' and nextLength >= 0,
        'H3 scroll contentSize must be a non-negative number'
      )
      contentLength = nextLength
      apply()
      offset = MathMin(offset, maxOffset)
      apply()
      if onScroll then onScroll(offset) end
    end,
  }

  return layout
end

---@param layout openmw.ui.Layout
---@return H3.ScrollController?
local function controller(layout) return Controllers[layout] end

---The layout that holds a container's children and those children by position, for focus to
---walk. A child can be scrolled to when it gives a pixel `position` and `size`; the engine does not
---report where it placed anything else.
---@param layout openmw.ui.Layout
---@return openmw.ui.Layout? body
---@return H3UI.FocusRows? rows
local function rows(layout)
  local found = Controllers[layout]
  if not found then return end

  local held = found.content
  local horizontal = found.horizontal

  return held,
    {
      axis = horizontal and 'horizontal' or 'vertical',
      count = function() return #held.content end,
      first = function() return 1 end,
      ensure = function(index)
        local child = held.content[index]
        -- A nested Element stands for the layout it was created from.
        local childLayout = Type(child) == 'table' and child or child and child.layout
        local props = childLayout and childLayout.props
        local position, size = props and props.position, props and props.size
        if position and size then
          if horizontal then
            found.reveal(position.x, size.x)
          else
            found.reveal(position.y, size.y)
          end
        end
        return child
      end,
    }
end

return {
  barSpace = BarThickness + BarGap,
  rows = rows,
  build = scroll,
  controller = controller,
  thumbMetrics = thumbMetrics,
}
