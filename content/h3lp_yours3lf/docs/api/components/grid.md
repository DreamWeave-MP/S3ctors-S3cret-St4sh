---
title: grid
description: Arrange items into fixed-column horizontal rows.
weight: 24
extra:
  kind: api
---

Builds a vertical Flex containing horizontal Flex rows. `items` are assigned in order; `columns` defaults to `1`, and values below `1` are treated as `1`.

## Example

```lua
local ui = require 'openmw.ui'
local util = require 'openmw.util'
local H3UI = require('openmw.interfaces').H3UI

local iconSize = util.vector2(72, 72)
local red = util.color.rgb(1, 0, 0)
local green = util.color.rgb(0, 1, 0)
local blue = util.color.rgb(0, 0, 1)

ui.create {
  type = ui.TYPE.Container,
  layer = 'Windows',
  content = ui.content {
    H3UI.grid {
      columns = 3,
      items = {
        H3UI.itemSlot {
          resource = { path = 'white' },
          count = 1,
          iconProps = { size = iconSize, color = red },
        },
        H3UI.itemSlot {
          resource = { path = 'white' },
          count = 2,
          iconProps = { size = iconSize, color = green },
        },
        H3UI.itemSlot {
          resource = { path = 'white' },
          count = 3,
          iconProps = { size = iconSize, color = blue },
        },
      },
    },
  },
}
```

## Parameters

| Field | Type | Description |
| --- | --- | --- |
| `items` | table | Child layouts assigned in order. |
| `columns` | integer? | Items per row; defaults to `1`. |
| `columnGap` | number? | Horizontal space inserted between items in each row. |
| `rowGap` | number? | Vertical space inserted between generated rows. |
| `rowProps` | table? | Properties copied to each generated row. |
| `template` | openmw.ui.Template? | Replaces the default grid template. |

Common layout fields are documented on the [UI Components overview](@/h3lp_yours3lf/docs/api/components/_index.md).

## Scrolling

With `scroll = true` the grid's rows sit in a [scroll](@/h3lp_yours3lf/docs/api/components/scroll.md) container, as a [list](@/h3lp_yours3lf/docs/api/components/list.md#scrolling)'s do.

| Field | Type | Description |
| --- | --- | --- |
| `scroll` | boolean? | Put the rows in a scroll container. Off by default. |
| `rowHeight` | number | Height every row shares, in pixels, without `rowGap`. Required with `scroll`. |
| `props.size` | Vector2 | Size of the container in pixels. Required with `scroll`. |
| `offset`, `step`, `onScroll` | | As for `scroll`. `step` defaults to two rows. |

`renderItem`, `itemCount` and `overscan` build only the rows in view, as for a [list](@/h3lp_yours3lf/docs/api/components/list.md#building-only-the-rows-in-view); `renderItem` returns one item, and the grid makes the rows.

The `itemGrid` recipe takes the same fields, and `windowed = true` in place of `renderItem`. A grid does not re-derive hover after a wheel turn the way a list does, because it is not told how wide its items are.

## See also

[list](@/h3lp_yours3lf/docs/api/components/list.md) · [itemSlot](@/h3lp_yours3lf/docs/api/components/item-slot.md) · [row](@/h3lp_yours3lf/docs/api/components/row.md)
