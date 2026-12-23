---
title: tabs
description: Build a selectable tab strip without owning page content.
weight: 43
extra:
  kind: api
---

Builds a horizontal row of buttons. The selected tab has the theme's active color, and a tab under the pointer its hover color, as in a list. It does not create, hide, or update page content.

## Example

```lua
local pages = {
  'General',
  'Advanced',
}
local page = ui.text {
  text = pages[1],
}

ui.column {
  children = {
    ui.tabs {
      items = pages,
      onSelect = function(_, label)
        page.props.text = 'Showing ' .. label
      end,
    },
    page,
  },
}
```

## Parameters

| Field | Type | Description |
| --- | --- | --- |
| `items` | table | Tab labels or value entries. |
| `selected` | integer? | Initial selected index. |
| `onSelect` | function? | Receives the index and selected item. |
| `joined` | boolean? | Draw the tabs as equal cells of one thinly framed box, with a line of the same border between them. Requires `props.size` in pixels. |
| `buttonProps` | table? | Base button properties. |
| `selectedProps` | table? | Properties merged onto the selected button. |
| `labelProps` | table? | Base label properties. |
| `selectedLabelProps` | table? | Properties merged onto the selected label. |
| `selectedPrefix` | string? | Put before the selected label. Nothing by default. |
| `selectedSuffix` | string? | Put after the selected label. Nothing by default. |

Common layout fields are documented on the [UI Components overview](@/h3lp_yours3lf/docs/api/components/_index.md). Page content and durable selection remain caller-owned.

## See also

[selector](@/h3lp_yours3lf/docs/api/components/selector.md) · [button](@/h3lp_yours3lf/docs/api/components/button.md) · [window](@/h3lp_yours3lf/docs/api/components/window.md)
