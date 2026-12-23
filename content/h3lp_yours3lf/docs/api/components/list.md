---
title: list
description: Build a vertical list from items or child layouts.
weight: 22
extra:
  kind: api
---

Builds a vertical `ui.TYPE.Flex`. Use `items` for a list of layouts, or `children` or `content` when the source is already named that way.

## Example

```lua
local ui = require 'openmw.ui'
local H3UI = require('openmw.interfaces').H3UI

ui.create {
  type = ui.TYPE.Container,
  layer = 'Windows',
  content = ui.content {
    H3UI.list {
      items = {
        H3UI.listItem {
          label = 'First entry',
        },
        H3UI.listItem {
          label = 'Second entry',
        },
      },
    },
  },
}
```

## Parameters

| Field | Type | Description |
| --- | --- | --- |
| `items` | table? | Child layouts; used when `content` and `children` are absent. |
| `content` | table? | Child content; takes precedence over `children` and `items`. |
| `children` | table? | Child layouts; takes precedence over `items`. |
| `template` | openmw.ui.Template? | Replaces the default list template. |

Common layout fields are documented on the [UI Components overview](@/h3lp_yours3lf/docs/api/components/_index.md).

## Scrolling

With `scroll = true` the rows sit in a [scroll](@/h3lp_yours3lf/docs/api/components/scroll.md) container. The list works out the content length itself, so it must be told how high its rows are.

```lua
H3UI.list {
  scroll = true,
  itemHeight = 20,
  props = { size = util.vector2(240, 200) },
  items = rows,
}
```

| Field | Type | Description |
| --- | --- | --- |
| `scroll` | boolean? | Put the rows in a scroll container. Off by default. |
| `itemHeight` | number or function | Height every row shares, in pixels, or a function that receives an index and returns that row's height. Required with `scroll`. |
| `props.size` | Vector2 | Size of the container in pixels. Required with `scroll`. |
| `offset`, `step`, `onScroll` | | As for `scroll`. `step` defaults to two rows, or to that of `scroll` when `itemHeight` is a function. |

`props.gap`, `props.align` and `props.arrange` still lay the rows out; the other properties place the container. The slots of `scroll` are not exposed on a list: wrap a plain list in `scroll` to style its bar.

`ui.scroller(listLayout)` returns the scroll handle with these added:

| Function | Description |
| --- | --- |
| `setItems(items)` | Replaces the rows and the content length. |
| `reveal(index)` | Scrolls just far enough to show a row. |
| `rowAt(index)` | The row's layout. |

A wheel turn moves the rows under a pointer that has not moved, and the engine reports what is under the pointer only when it moves. The list tells the row that arrived under the pointer that it is hovered, and the row that left that it is not.

The engine does not report how high it drew a row, so give each row a `size` that agrees with `itemHeight` when the heights differ. The heights are read again by `setItems` and `setItemCount`.

The `searchableList` recipe takes `scroll` and `itemHeight` for its results, with the size in `listProps`. A function for `itemHeight` receives the index of an item, whatever the query leaves out, and needs `windowed`. It passes `offset` and `onScroll` on, so an application that rebuilds the list can keep the player's place. `ui.scroller` takes the layout it returns too: change the items and call `refresh` to draw the rows in view again, and nothing else. Keep that handle in one variable that the next list replaces. A callback of the list that held it would keep the list in memory.

### Building only the rows in view

A scrolling list that is given `renderItem` instead of `items` builds the rows in view and a few beyond each end, and replaces them as the view moves. A row that stays in range keeps its layout, and with it its hover and selection.

```lua
H3UI.list {
  scroll = true,
  itemHeight = 20,
  itemCount = #tracks,
  renderItem = function(index) return H3UI.listItem { label = tracks[index].name } end,
  props = { size = util.vector2(240, 200) },
}
```

| Field | Type | Description |
| --- | --- | --- |
| `renderItem` | function? | Receives an index and returns that row's layout. |
| `itemCount` | integer | Number of rows. Required with `renderItem`. |
| `overscan` | integer? | Rows built beyond each end of the view. Defaults to `4`. |

The handle adds `setItemCount(count)`, `refresh()` to rebuild the rows in view after the data changed, and `builtRange()`. `rowAt(index)` returns nothing for a row that is not built, so do not keep row layouts: keep indexes.

Measured in game with rows of one `listItem`, scrolling every frame: at 2,000 rows a frame took 225 ms with every row built and 8 ms with the rows in view, and the list took 441 ms against 16 ms to open. At 200 rows it was 16 ms against 8 ms a frame.

`searchableList` and `itemGrid` take `windowed = true` beside `scroll` and build their rows the same way.

## See also

[listItem](@/h3lp_yours3lf/docs/api/components/list-item.md) · [grid](@/h3lp_yours3lf/docs/api/components/grid.md) · [column](@/h3lp_yours3lf/docs/api/components/column.md)
