---
title: itemSlot
description: Display an activatable icon slot with an optional count.
weight: 35
extra:
  kind: api
---

Builds a bordered icon slot with an optional count. The H3 frame renders above the icon, and a supplied `props.size` fixes the total slot dimensions so icon/count content cannot resize the slot. It does not inspect inventory or query game state. Use `onActivate` when selecting or using the represented item.

## Example

```lua
local H3UI = require('openmw.interfaces').H3UI

local potion = H3UI.itemSlot {
    resource = {
        path = 'white',
    },
    count = 4,
    selected = selectedItemId == potionId,
    onActivate = function()
        selectPotion()
        return true
    end,
}
```

## Parameters

| Field | Type | Description |
| --- | --- | --- |
| `resource` | openmw.ui.TextureResource or openmw.ui.TextureResourceOptions | Icon texture resource or options for one. |
| `count` | number? | Optional count rendered over the icon. |
| `selected` | boolean? | Highlights the slot with the active theme color and exposes selected-state styling to H3UI themes. |
| `onActivate` | function? | Runs when the slot is activated. |
| `iconProps` | table? | Properties for the icon. |
| `countProps` | table? | Properties for the count label. |
| `template` | openmw.ui.Template? | Replaces the default H3UI slot frame. |
| `draggable` | boolean? | The slot's contents can be dragged to another slot. |
| `onDragStart` | function? | `fun(source)`. Runs when a drag begins in this slot. Return `false` to refuse it. |
| `onDrop` | function? | `fun(source, target)`. Runs on the slot that took a drop. Makes the slot a drop target. |
| `acceptsDrop` | boolean or function? | Whether this slot takes a drop. Without it, a slot with `onDrop` takes every drop. A function is called as `fun(source, target)` and must return `true` to take the drop. |
| `onDragEnd` | function? | `fun(source, target)`. Runs on the slot the drag began in when the drag ends, however it ends. `target` is the slot that took the drop, or `nil` when none did. |

Common layout fields are documented on the [UI Components overview](@/h3lp_yours3lf/docs/api/components/_index.md). Count values become text during construction; live inventory changes require an owner update or rebuild.

## Drag and drop

A slot with `draggable = true` can be dragged, and a slot with `onDrop` can take a drop. H3UI reports which slot the drag left and which one took it. The application moves the item and rebuilds the slots.

```lua
local function slot(bag, index)
    local item = bags[bag][index]
    return H3UI.itemSlot {
        name = bag .. index,
        userData = { bag = bag, index = index },
        resource = item and item.icon,
        count = item and item.count,
        draggable = item ~= nil,
        acceptsDrop = function(source, target)
            return fits(source.userData, target.userData)
        end,
        onDrop = function(source, target)
            moveItem(source.userData, target.userData)
            rebuild()
        end,
        onDragEnd = function(source, target)
            if not target then playSound 'item put back' end
        end,
    }
end
```

`source` and `target` each hold the `name` and `userData` their slot was built with. They are not layouts: a slot rebuilt during the drag is still the same slot to the application.

The player presses the slot and moves the pointer. Once the pointer has travelled four pixels, `onDragStart` runs and the slot's icon follows the pointer above every window. Letting go over a slot that takes the drop runs that slot's `onDrop`, then the source's `onDragEnd` with the target.

Three endings run `onDragEnd` with no target and nothing else:

- letting go over the slot the drag began in. This is not a click, and `onActivate` does not run;
- letting go over a slot that refuses the drop, or has no `onDrop`;
- letting go anywhere else.

A drag also ends this way when its window closes under the pointer. One drag runs at a time, and source and target can belong to different scopes and different windows of the same script context.

### Without a pointer

Activate on a focused draggable slot picks its contents up, and `onDragStart` runs as it does for the pointer. Activate on another slot places them there, by the same rules as letting go over it. Activate on the slot they came from, or Cancel anywhere, puts them back. Closing a surface also puts a carried item back.

Cancel abandons a pointer drag the same way. Cancel that ends a drag or a carry does not reach the surface's `onCancel`.

While an item is carried its icon waits at the foot of the screen. Lua cannot read where a slot is drawn, so the icon cannot ride on the focused slot.

While the pointer is dragging, Activate on a slot does nothing: one item moves at a time. Activate on a draggable slot picks up, so it does not run that slot's `onActivate`. A slot that is not draggable still activates when nothing is carried.

The source slot looks the same while its contents are dragged. To dim or empty it, restyle it in `onDragStart` and put it back in `onDragEnd`.

The dragged icon is 32 pixels square unless the slot sets `iconProps.size`. A slot without a `resource` drags with no icon.

## See also

[grid](@/h3lp_yours3lf/docs/api/components/grid.md) · [image](@/h3lp_yours3lf/docs/api/components/image.md) · [iconButton](@/h3lp_yours3lf/docs/api/components/icon-button.md)
