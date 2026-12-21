---
title: scroll
description: Show content longer than its frame, with a scroll bar.
weight: 25
extra:
  kind: api
---

Builds a fixed-size viewport over a content area that is longer than it, and a scroll bar drawn from the chrome's scroll art. The content is cropped to the viewport and moved by the scroll offset.

## Example

```lua
local util = require 'openmw.util'

local rows = {}
for index = 1, 40 do
  rows[index] = ui.text {
    text = string.format('Track %d', index),
    props = { position = util.vector2(0, (index - 1) * 20) },
  }
end

ui.scroll {
  contentSize = 40 * 20,
  props = { size = util.vector2(240, 200) },
  children = rows,
}
```

## Parameters

| Field | Type | Description |
| --- | --- | --- |
| `contentSize` | number | Length of the content along the scroll direction, in pixels. Required. |
| `direction` | string? | `'vertical'` (default) or `'horizontal'`. |
| `offset` | number? | Initial scroll offset in pixels. Clamped to the content. |
| `step` | number? | Pixels moved by one step. Defaults to `36`. |
| `onScroll` | function? | Receives the new offset after it changes. |
| `children` | table? | Layouts placed in the scrolled content area. |
| `viewportProps`, `trackProps`, `thumbProps`, `buttonStartProps`, `buttonEndProps` | table? | Properties for the matching part. |

Common layout fields are documented on the [UI Components overview](@/h3lp_yours3lf/docs/api/components/_index.md).

## Sizes

`props.size` is required and is in pixels; a relative size raises an error. Lua cannot read where the engine placed a widget, so the component cannot measure its content either: `contentSize` is required, and a missing one raises an error during construction instead of producing a view that silently does not scroll.

The scroll bar takes 18 pixels off the side of the viewport (below it for a horizontal one), whether or not it is shown. It is hidden while the content fits.

The content area is as wide as the viewport and `contentSize` long. Children are positioned inside it, so a `column` or `list` placed as the only child lays its rows out as usual.

## Scrolling

The mouse wheel over the container, a press on either arrow, and `step` all move by `step` pixels. A press on the track beside the thumb moves by one viewport. Dragging the thumb follows the pointer, and keeps following it when the pointer leaves the thumb.

A wheel turn that cannot move the container any further is passed to the widget around it, so a scroll container inside another hands the wheel outward at either end of its content.

## Focus

Up and Down move focus through the children of a vertical container, Left and Right through those of a horizontal one. Focus scrolls a direct child into view when the child has a pixel `position` and `size`; see [Keeping the focused control in view](@/h3lp_yours3lf/docs/api/interfaces/h3ui.md#keeping-the-focused-control-in-view). For rows of equal height, `list` with `scroll = true` does this without positions.

## Driving it from code

`ui.scroller(scrollLayout)` returns the container's handle:

| Function | Description |
| --- | --- |
| `offset()` | The current offset in pixels. |
| `maxOffset()` | The largest offset the content allows. |
| `scrollTo(offset)` | Clamps and moves. Returns whether the offset changed, and calls `onScroll` when it did. |
| `setContentSize(length)` | Changes the content length, clamps the offset, and calls `onScroll`. |

`ui.setChildren(scrollLayout, children)` replaces the scrolled children, not the viewport and bar around them. Call `setContentSize` as well when the new children are a different length.

## Keeping a long scroll cheap

Every scroll redraws the Element the container is mounted in, and a redraw visits every widget of that Element. Put the scrolled children in a nested Element of their own and a scroll moves them without visiting them. `ui.isolate` builds one, owned by a child scope:

```lua
local area = windowUi.isolate(function(inner)
  return inner.scroll {
    contentSize = #rows * 20,
    props = { size = util.vector2(240, 300) },
    children = {
      inner.isolate(function(content) return content.column { children = rows } end),
    },
  }
end)
```

`area` is an Element: place it among a layout's children. The outer `isolate` keeps a scroll from redrawing the window; the inner one keeps it from redrawing the rows. Measured in game with 1,000 text rows in a window of 300 other widgets, scrolling every frame: 26 ms a frame with neither, 23 ms with only the outer one, 10 ms with both, against 6 ms idle. With 30 rows the three are within a millisecond of each other, so short content does not need it.

`isolate` must be called on a child scope, because the nested Elements are destroyed by that scope's `destroy`.

## See also

[list](@/h3lp_yours3lf/docs/api/components/list.md) · [grid](@/h3lp_yours3lf/docs/api/components/grid.md) · [slider](@/h3lp_yours3lf/docs/api/components/slider.md)
