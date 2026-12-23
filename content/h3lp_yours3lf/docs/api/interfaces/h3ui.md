---
title: H3UI
description: Build H3 interfaces through one ergonomic constructor facade and render them with the player's configured appearance.
weight: 15
extra:
  kind: api
---

{{ api_signature(value="require 'openmw.interfaces'.H3UI → H3UI") }}

`I.H3UI` is the normal entry point for H3 interface code. Components and recipes are exposed through the same constructor facade, so ordinary mod code does not need to know which module implements a control or whether a higher-level surface is internally a recipe.

```lua
local I = require 'openmw.interfaces'
local ui = I.H3UI

return ui.window {
    title = 'My Mod',

    ui.column {
        gap = 8,
        ui.text 'Configuration',
        ui.toggle {
            label = 'Enabled',
            value = enabled,
            onChange = setEnabled,
        },
        ui.button {
            label = 'Apply',
            tone = 'positive',
            onActivate = apply,
        },
    },
}
```

There is no component import list in normal H3UI code. `ui.window`, `ui.column`, `ui.button`, `ui.settings`, `ui.itemGrid`, and the rest all return ordinary caller-owned `openmw.ui.Layout` values.

{% usage_note(title="Installed interface · Menu and player") %}
The plugin installs `I.H3UI` in menu and player contexts. Local and global scripts cannot use OpenMW UI and do not receive this facade.
{% end %}

{% usage_note(title="Construction is not mounting") %}
H3UI does not create or own the caller's root element, choose a layer, or persist application state; the one exception is a [described settings page](#settings-a-mod-describes-once), which stores the settings it shows. Mount the returned root layout yourself. For interactive mounted UI, give a scope an `element` resolver as shown under [Mounting interactive UI](#mounting-interactive-ui); H3 then redraws its own semantic mutations. Element-backed scopes coalesce all H3-owned invalidations produced while processing a frame into at most one `Element:update()` per mounted root on the following H3UI frame flush. Most components and recipes only return layouts. A recipe that creates a nested Element for an isolated update domain requires a child scope created with `scope.child()`; that child scope owns and destroys the nested Element. The immortal `I.H3UI` facade and a root `I.H3UI.scope()` cannot be used for those recipes. Use `ui.setChildren()` for localized structural replacement, and rebuild the root only when genuinely necessary.
{% end %}

## The normal constructor surface

The public component constructors are:

| Constructor | Component |
| --- | --- |
| [`bookFrame`](@/h3lp_yours3lf/docs/api/components/book-frame.md) | Framed book-style content. |
| [`box`](@/h3lp_yours3lf/docs/api/components/box.md) | Fixed or relative-size container. |
| [`button`](@/h3lp_yours3lf/docs/api/components/button.md) | Activatable labelled control. |
| [`collapsible`](@/h3lp_yours3lf/docs/api/components/collapsible.md) | Expandable content region. |
| [`column`](@/h3lp_yours3lf/docs/api/components/column.md) | Vertical flex layout. |
| [`divider`](@/h3lp_yours3lf/docs/api/components/divider.md) | Horizontal or vertical rule. |
| [`grid`](@/h3lp_yours3lf/docs/api/components/grid.md) | Multi-column item layout. |
| [`iconButton`](@/h3lp_yours3lf/docs/api/components/icon-button.md) | Activatable icon control. |
| [`image`](@/h3lp_yours3lf/docs/api/components/image.md) | Image or texture layout. |
| [`itemSlot`](@/h3lp_yours3lf/docs/api/components/item-slot.md) | Item icon and count layout. |
| [`list`](@/h3lp_yours3lf/docs/api/components/list.md) | List content container. |
| [`listItem`](@/h3lp_yours3lf/docs/api/components/list-item.md) | Activatable labelled list row. |
| [`meter`](@/h3lp_yours3lf/docs/api/components/meter.md) | Bounded fill meter. |
| [`numberInput`](@/h3lp_yours3lf/docs/api/components/number-input.md) | Numeric text input. |
| [`row`](@/h3lp_yours3lf/docs/api/components/row.md) | Horizontal flex layout. |
| [`scroll`](@/h3lp_yours3lf/docs/api/components/scroll.md) | Fixed viewport over longer content, with a scroll bar. |
| [`searchInput`](@/h3lp_yours3lf/docs/api/components/search-input.md) | Search text input with clear control. |
| [`selector`](@/h3lp_yours3lf/docs/api/components/selector.md) | Previous/next value selector. |
| [`slider`](@/h3lp_yours3lf/docs/api/components/slider.md) | Bounded pointer-controlled value. |
| [`spacer`](@/h3lp_yours3lf/docs/api/components/spacer.md) | Empty fixed or growing space. |
| [`tabs`](@/h3lp_yours3lf/docs/api/components/tabs.md) | Tab-selection row. |
| [`text`](@/h3lp_yours3lf/docs/api/components/text.md) | Text layout. |
| [`textInput`](@/h3lp_yours3lf/docs/api/components/text-input.md) | Single-line text input. |
| [`toggle`](@/h3lp_yours3lf/docs/api/components/toggle.md) | Boolean labelled control. |
| [`tooltip`](@/h3lp_yours3lf/docs/api/components/tooltip.md) | Tooltip content layout. |
| [`window`](@/h3lp_yours3lf/docs/api/components/window.md) | Movable and resizable window. |

The built-in high-level recipe constructors are:

| Constructor | Relevant components |
| --- | --- |
| `confirmDialog` | [`bookFrame`](@/h3lp_yours3lf/docs/api/components/book-frame.md), [`button`](@/h3lp_yours3lf/docs/api/components/button.md), [`row`](@/h3lp_yours3lf/docs/api/components/row.md) |
| `dialog` | [`bookFrame`](@/h3lp_yours3lf/docs/api/components/book-frame.md) |
| `itemGrid` | [`grid`](@/h3lp_yours3lf/docs/api/components/grid.md), [`itemSlot`](@/h3lp_yours3lf/docs/api/components/item-slot.md) |
| `searchableList` | [`searchInput`](@/h3lp_yours3lf/docs/api/components/search-input.md), [`list`](@/h3lp_yours3lf/docs/api/components/list.md), [`listItem`](@/h3lp_yours3lf/docs/api/components/list-item.md) |
| `section` | [`column`](@/h3lp_yours3lf/docs/api/components/column.md), [`row`](@/h3lp_yours3lf/docs/api/components/row.md), [`text`](@/h3lp_yours3lf/docs/api/components/text.md), [`divider`](@/h3lp_yours3lf/docs/api/components/divider.md) |
| `settings` | [`column`](@/h3lp_yours3lf/docs/api/components/column.md), [`row`](@/h3lp_yours3lf/docs/api/components/row.md), [`text`](@/h3lp_yours3lf/docs/api/components/text.md), [`toggle`](@/h3lp_yours3lf/docs/api/components/toggle.md), [`slider`](@/h3lp_yours3lf/docs/api/components/slider.md), [`numberInput`](@/h3lp_yours3lf/docs/api/components/number-input.md), [`selector`](@/h3lp_yours3lf/docs/api/components/selector.md), [`textInput`](@/h3lp_yours3lf/docs/api/components/text-input.md) |
| `tabbedWindow` | [`window`](@/h3lp_yours3lf/docs/api/components/window.md), [`tabs`](@/h3lp_yours3lf/docs/api/components/tabs.md), [`column`](@/h3lp_yours3lf/docs/api/components/column.md) |

From the caller's perspective they work the same way:

```lua
local ui = I.H3UI

local title = ui.text 'Inventory'

local actions = ui.row {
    gap = 6,
    ui.button { label = 'Equip', onActivate = equip },
    ui.button { label = 'Drop', tone = 'negative', onActivate = drop },
}

local settings = ui.settings {
    fields = {
        {
            label = 'Enabled',
            kind = 'toggle',
            value = enabled,
            onChange = setEnabled,
        },
    },
}
```

`text` accepts a string or number shorthand. Container-like constructors can place child layouts directly in the array part of their option table; H3 canonicalizes those values to `children`. `row` and `column` may insert spacing with `gap`. `spacer(width, height)` is available when fixed spacing is clearer than an options table.

Component options are flat. H3UI metadata such as `role`, `variant`, `tone`, `class`/`classes`, and `style` sits beside ordinary component options. Invalidation is scope-owned rather than component-owned:

```lua
ui.button {
    role = 'destructiveAction',
    tone = 'negative',
    label = 'Delete',
    onActivate = delete,
}
```

## Semantic callbacks

Normal controls expose callbacks for their ordinary interaction instead of requiring raw OpenMW event plumbing. Examples include:

```lua
ui.button {
    label = 'Apply',
    onActivate = apply,
}

ui.textInput {
    text = filter,
    onChange = setFilter,
}

ui.toggle {
    value = enabled,
    onChange = setEnabled,
}

ui.selector {
    items = modes,
    selected = selectedMode,
    onSelect = selectMode,
}
```

Raw `events` remain available for behavior outside a component's semantic contract.

## Scopes

Use a scope when a mounted surface needs redraws or local recipes:

```lua
local ui = I.H3UI.scope {
    element = function()
        return element
    end,
}
```

Appearance is shared and player-configured; a scope does not create a private theme.

A scope may also define local recipes:

```lua
local ui = I.H3UI.scope {
    recipes = {
        characterCard = function(ui, spec)
            return ui.column {
                role = 'root',
                gap = 4,
                ui.text { role = 'name', text = spec.name },
                ui.text { role = 'level', text = 'Level ' .. tostring(spec.level) },
            }
        end,
    },
}

local card = ui.characterCard {
    name = 'Jiub',
    level = 1,
}
```

Local recipes become named constructors on that scope automatically. Recipe callbacks receive the same constructor vocabulary for public components and recipes, while preserving recipe identity for theme selectors. `ui.spec()` mirrors that scoped vocabulary for declarative specs, including local recipe names. `ui.component(name, ...)` and `ui.recipe(name, ...)` remain available when a name is genuinely dynamic.

A scope also provides `ui.setChildren(layout, children)` for replacing the content of an already-mounted layout:

```lua
local function refilter()
    ui.setChildren(spellBox, { buildListBody() })
end
```

The layout keeps its identity; child layouts are rebuilt by the caller. Removed layouts leave the rendered subtree on update; explicitly supplied Elements remain caller-owned. Safe to call from event handlers, including handlers on widgets outside the replaced subtree. Each call should still represent a real structural replacement, but several replacements or semantic mutations during the same input frame share the same queued root redraw.

For an existing H3 component, mutate a semantic slot instead of rebuilding the component:

```lua
ui.patch(itemLayout, {
    count = { props = { text = tostring(count) } },
})
```

`patch` accepts the component's registered `props` and `external` slots and invalidates the owning scope. Selectable components also retain their selection state:

```lua
ui.setSelected(oldItemLayout, false)
ui.setSelected(newItemLayout, true)
```

These operations change retained targets only. They do not rerun component resolvers or rebuild child layout graphs.

### Child scopes as update domains

A root scope can mint a child scope sharing its theme, recipes, and tokens while owning a separate invalidation target:

```lua
local menuUi = I.H3UI.scope {
    element = function()
        return element
    end,
}

local listUi = menuUi.child {
    element = function()
        return listElement
    end,
}
```

Build the independently-mutating subtree through the child, mount it in its own nested Element, and `listUi.setChildren()` invalidates only that Element. `menuUi.isolate(function(inner) return inner.list { ... } end)` does those three steps in one call on a child scope: it returns the nested Element and the new child scope that owns it. A scope tracks child scopes; call `listUi.destroy()` to tear down that update domain independently, or call `menuUi.destroy()` to recursively destroy it with the root surface. OpenMW detaches nested Elements rather than destroying them automatically. This is how large surfaces isolate frequently-rebuilt regions (filterable lists, grids, detail panels) without callers losing the lifetime handle for the dirty domain.

## Focus and navigation

H3UI tracks which generated controls can take focus: `button`, `iconButton`, `toggle`, `slider`, `selector`, `tabs`, `textInput`, `numberInput`, `searchInput`, `listItem`, `itemSlot` and `collapsible`. A control built with `disabled = true` or `focusable = false` is left out.

Lua cannot read where the engine placed a widget, so focus order is the order the layouts were declared in, and each control is known by the rows and columns that hold it. A composite control is one stop: the buttons inside a `selector` are not visited separately. `ui.focusOrder(layout)` returns the controls under a layout in that order; without an argument it uses the layout of the scope's Element.

### Moving focus

`ui.surface()` returns a handle on the scope's mounted Element as a surface focus can move on:

```lua
local surface = ui.surface()

surface.intent 'down' -- 'up', 'down', 'left' or 'right'; returns whether focus moved
surface.focus(layout) -- put focus on one control, or clear it with nil
surface.focused() -- the control that holds focus
```

Up and Down move along a `column`, Left and Right along a `row`. A move the container cannot make is passed to the container around it, so Right at the end of a row goes to whatever sits beside the row, and Down in a row goes to what is below it. Moving down into a row keeps the place focus had in the row it left, so a column of rows behaves as a grid; `grid` and `itemGrid` are built that way. Children placed by hand in a `box` or a plain Widget have no direction, so any move steps through them in the order they were declared.

Focus stops at the edge. Pass `focusWrap = true` to a `row`, `column`, `list` or `grid` to make it wrap from one end to the other.

The first move on a surface that has no focus puts it on the first control, or the last when the move is Up or Left.

### Keeping the focused control in view

Moving focus to a control scrolls every scrolling container around it just far enough to show it:

- In a scrolling `list` or `grid`, the row is scrolled into view. A list that builds its rows on demand builds the row focus moves to, so focus can walk all of it.
- In a `scroll` container, a direct child that has a pixel `position` and `size` is scrolled into view. The engine does not report where it placed anything else, so a child without both is not scrolled to. Up and Down move through the children of a vertical container, Left and Right through those of a horizontal one.

Only a move scrolls: an intent, or `surface.focus(layout)`. When the player scrolls the focused row away with the wheel, the view stays where they put it. In a list that builds rows on demand the row may stop existing; focus is not shown until it is built again, `surface.focused()` returns `nil`, and the next intent scrolls back to the row and acts from there.

Focus is remembered by the control's place and not by its layout: the `name` of each layout on the way down to it, or its position where a layout has no name. When content is replaced, focus stays on the control with the same place. When that control is gone it goes to the nearest one left. Name the controls and containers whose order can change.

### Activate and Cancel

`surface.intent 'activate'` does what a click on the focused control does: it runs the control's `onActivate`, flips a `toggle`, opens or closes a `collapsible`. There is no pointer, so the handler's event argument is `nil`. With nothing focused, Activate does nothing and returns `false`.

`surface.intent 'cancel'` is offered to the focused control first. When the control does not use it, it runs the surface's `onCancel`:

```lua
local surface = ui.surface {
    onCancel = function() closeWindow() end,
}
```

`'use'` and `'remove'` are for what is selected in the window, such as a song in a list. They are offered to the focused control first, and then to the surface's `onIntent`, which returns whether it did anything:

```lua
local surface = ui.surface {
    onIntent = function(intent)
        if intent == 'use' then return playSelected() end
        return removeSelected()
    end,
}
```

`onPress` is offered every key and button that is pressed while the surface is on top, before it becomes an intent. Return `true` to keep the press. That is how a window lets the player pick a key:

```lua
local surface = ui.surface {
    onPress = function(device, button)
        if not picking then return false end
        bind(device, button)
        return true
    end,
}
```

`onFocus` is given the layout of the control that gets focus, or `nil` when none has it. Use it to say more about that control, for players who have no pointer to rest on it. The layout is a new one after a redraw, so look up what belongs to it rather than keep it.

A `collapsible` is one stop, at its header, and the controls in its open body are stops of their own below it.

### Which surface receives intents

Open surfaces form a stack, and the one opened last receives intents. `ui.surface()` opens the surface it returns.

```lua
local editor = editorUi.surface()
local confirm = confirmUi.surface { onCancel = closeConfirm } -- now on top

confirm.close() -- the editor receives intents again, with focus where it was
editor.open() -- bring a surface back to the top
editor.isTop()
```

`close` removes that surface wherever it sits in the stack, so surfaces can close in any order. Destroying a scope closes its surfaces. A surface that is covered keeps its place but does not show focus until it is on top again. A surface whose Element is gone is passed over.

`surface.intent` always acts on its own surface, on top or not. Input from the player goes to the top surface only.

A scope's own redraws find the focused control again by themselves. After replacing a surface's layout by hand, call `surface.refresh()`.

### Input from the player

H3 turns button presses into intents and delivers them to the top surface. The buttons are the eight bindings on the H3UI page of the settings: W, A, S, D, Enter, Backspace, Space for Use and Delete for Remove on the keyboard, and the D-pad, A, B, X for Use and Y for Remove on a controller, until the player changes them. A binding the player cleared does nothing.

Menu scripts and player scripts each have their own H3UI and their own surfaces. The menu's receives presses while the main menu is up, with or without the options window over it. The player's receives them in any other interface mode. Neither receives them during play, so a HUD is not navigated by the movement keys.

The engine does not say when a settings page is on screen, so a surface over one cannot simply stay open: it would act on presses meant for another page. H3's own binding page opens its surface while the pointer rests on the page and closes it when the pointer leaves. Rest the pointer on that page and the bound keys or a controller move through its buttons, Activate starts recording, clears or restores a binding.

A text field keeps the key presses it is given. While the player types in a field, letters, Enter and Backspace go to the field and focus does not move; a controller still moves it.

The engine reports a held key once, so holding a direction moves focus one step.

### What each control does with an intent

The focused control is offered every intent before focus moves:

| Control | Intent | Effect |
|---|---|---|
| `slider` | Left, Right | Lowers or raises the value by `step`, or by a twentieth of the range without one. |
| `selector` | Left, Right | Previous or next item. |
| `tabs` | Left, Right | Previous or next tab. |
| `collapsible` | Activate | Opens or closes the body. |
| `toggle` | Activate | Flips the value. |
| `itemSlot` | Activate | Picks up a draggable slot's contents, or places the carried ones. See [itemSlot](@/h3lp_yours3lf/docs/api/components/item-slot.md). |
| any other | Activate | Runs `onActivate`. |

A control that cannot use an intent lets it through: Left on a slider already at its minimum moves focus left, and Up and Down always move focus.

`tabs` shows focus on the selected tab, in `color.textPressed`, and does not take a `focused` theme rule.

A text input can hold focus, but Lua cannot hand it the engine's key focus, so typing still needs a click in the field.

## Mounting interactive UI

H3UI builds layouts; the application mounts the root. Give the root scope a function returning that mounted element; semantic controls then redraw themselves with no further plumbing. Recipes may create nested Elements for deliberately isolated update domains, but those recipes require a child scope rather than the immortal `I.H3UI` facade or a root scope. The child scope owns the nested Element and destroys it recursively with its parent; OpenMW itself detaches nested roots rather than destroying them with the parent.

```lua
local openmwUi = require 'openmw.ui'
local I = require 'openmw.interfaces'

local element

local ui = I.H3UI.scope {
    element = function()
        return element
    end,
}

local enabled = true

local layout = ui.window {
    title = 'My Mod',

    ui.toggle {
        value = enabled,
        onChange = function(value)
            enabled = value
        end,
    },
}

element = openmwUi.create {
    layer = 'Windows',
    content = openmwUi.content { layout },
}
```

The closure captures the local before the element exists, and keeps returning whatever it currently holds if the application ever destroys and recreates the element. Ownership stays split: the application owns `ui.create`, the layer, the root element lifetime, destruction, and application state. H3 manages the layouts it constructs, their semantic mutations, and redrawing those layouts. A recipe-created nested Element is the exception: its explicit child scope owns that update-domain Element and destroys it with the scope. H3 queues element-backed invalidations and flushes them once after input processing each frame; repeated invalidations from hover, press, release, sliders, recipe mutations, or several scopes resolving to the same root are deduplicated to one `Element:update()` for that root. An invalidation raised while that update is being flushed is deferred to the next frame rather than recursively redrawing. Passing `invalidate` to `I.H3UI.scope` instead remains available as an escape hatch when redraw needs custom handling; custom invalidators are caller-owned and are not coalesced by H3.

## Settings a mod describes once

A mod writes each settings group once, as data. From that one description H3UI registers the group with the engine's settings interface, which owns the defaults and keeps the values, and draws a page for it that is stored, themed and usable without a pointer.

```lua
---@omw-context menu
local I = require 'openmw.interfaces'

I.H3UI.registerSettingsPage {
    key = 'MyMod',
    l10n = 'MyMod',
    name = 'page_name',
    searchHints = 'my mod volume',
    groups = {
        {
            key = 'SettingsMyMod',
            l10n = 'MyMod',
            name = 'group_name',
            fields = {
                { key = 'enabled', kind = 'toggle', name = 'enabled_name', default = true },
                {
                    key = 'volume',
                    kind = 'slider',
                    name = 'volume_name',
                    description = 'volume_about',
                    default = 0.5,
                    min = 0,
                    max = 1,
                    enabledBy = 'enabled',
                },
            },
        },
    },
}
```

Any script reads the values as it always has: `storage.playerSection('SettingsMyMod'):get('volume')`.

`registerSettingsPage` is for menu scripts, the only ones that can add a page to the options window. Call it once every script has loaded; a script that loads before H3lp Yours3lf, as a replacement for one of the engine's own scripts does, can wait for its first `onFrame`.

### A group

| Field | Type | Description |
| --- | --- | --- |
| `key` | string | The storage section. The engine expects it to begin with `Settings`. |
| `l10n` | string | Localisation context of every name and description in the group. |
| `name` | string | Localisation key of the group's name. |
| `description` | string? | Localisation key of a sentence about the group. |
| `fields` | table | The group's fields, in the order they are shown. |
| `scope` | string? | `'player'`, the default and the only scope supported. |
| `permanentStorage` | boolean? | Whether values outlive a save. Defaults to true, which a menu script's group must be. |

### A field

| Field | Type | Description |
| --- | --- | --- |
| `key` | string | The key the value is stored under. |
| `kind` | string | `'toggle'`, `'slider'`, `'numberInput'`, `'selector'` or `'textInput'`; or one of the [other kinds](#fields-that-are-not-one-control). |
| `name` | string | Localisation key of the field's name. |
| `description` | string? | Localisation key of text shown at the bottom of the page while the pointer is on the field or it has focus. |
| `default` | boolean, number or string | Required, and of the kind's type. |
| `min`, `max` | number? | Limits of a number. A slider needs both. |
| `step` | number? | How far one press moves a number. Defaults to a twentieth of the range, or to one for a whole number and one without limits. What the player types is not rounded to it. |
| `integer` | boolean? | Whether a number is whole. |
| `options` | string[]? | What a selector offers: localisation keys, stored as written. |
| `enabledBy` | string? | A field of the same group that decides whether this one can be changed: a toggle that must be on, unless `enabledWhen` says otherwise. |
| `enabledWhen` | any? | The value the `enabledBy` field must have. |
| `minFrom`, `maxFrom` | table? | A limit that follows another number of the group: `{ key = 'other', offset = 1 }`. |

A description is checked when it is registered. An unknown kind, a missing default, a default outside its limits or not among a selector's options, a key used twice and a dependency on a field that does not exist each raise an error that names the group and the field. `H3UI.describeSettings(group)` runs the same check by itself and returns the checked group.

#### Fields that are not one control

- **`header`** is a title above the fields after it. It has a `name` and no `key`. Its `description` is also shown for those fields that have none.
- **`engine`** is drawn only by the engine's own page. It needs a `default` and the `renderer` to draw it with, and takes that renderer's `argument`.
- **`custom`** draws its own control:

| Option | Type | Description |
| --- | --- | --- |
| `build` | function | Returns the control's layout from `{ ui, value, enabled, width, height, events, set, redraw }`. Give `events` to every control it makes, and call `set(value)` to store a new value. |
| `width` | number | The room the control takes beside the name. |
| `height` | number? | The control's height, when it is taller than a line. |
| `default` | any? | Left out by a field that stores nothing under its key. A default needs a `renderer` as well, for the engine's own page. |
| `get` | function? | `get(stored)` returns the value to show, or nil for the default. |
| `set` | function? | `set(value, store)` writes a new value: call `store(value)` for this field, and write anything that has to change with it. |
| `reset` | function? | Puts the field back. Without it, the default goes through `set`. |
| `isDefault` | function? | Returns whether there is nothing to put back. Without it, that is when the field shows its default. |
| `dependsOn` | string[]? | Fields this one is drawn again after. |

A group may have a `reset` function too, for defaults that belong together. It runs in place of putting each field back.

### What the page does

- A change is written when it is made; there is no Apply button. A number or a line of text is written when its editing ends, not on every key.
- A value the section already holds is not written again.
- A stored value that is no longer valid, as after an update narrows a range, is shown as the nearest valid one and left alone in storage until the player changes the field.
- A change made anywhere else, by another script or the engine's own page, redraws the row it belongs to and the fields that lean on it.
- A field whose `enabledBy` toggle is off shows its value as text and is passed over by focus.
- A field that was changed has a button that puts it back to its default, and every group has one for all of its fields.
- A number stands between two buttons that step it, since nobody can type with a controller.
- The bottom of the page explains the field under the pointer or in focus, by its `description`, its header's or its group's.

### The engine's own page

The groups are registered with `I.Settings` under the page's `key`, so the engine refuses a section that was registered before and a group has one set of defaults. The engine draws no page of its own for them unless the registration says `enginePage = true`, in which case both pages show the same values and stay in step.

### Limits

- Only player sections can be described. A global section is refused.
- A registered page takes navigation intents only while the pointer rests on one of its controls, as the input page does.
- A page is as large as the options window is when it first opens: four fifths of the screen, less the window's own list and borders. Pass `size` to choose another, or `minWidth` for the narrowest the page can be: the options window scrolls sideways where it has less room. A page is laid out again when the game's own window changes size. The engine does not tell a script what size the options window has, so a page does not follow an options window the player has resized; the window scrolls a page it has become too small for.
- A field's name wraps in the room its control leaves, and a description wraps across the bottom of the page. A script cannot measure text, so the height of each is reckoned from its length, with room to spare.
- The engine's own page, where asked for, does not know `enabledBy`, `minFrom` or `maxFrom`: it shows a field's own limits.

## Advanced dynamic construction

String-based construction exists for code that genuinely chooses a component or recipe dynamically:

```lua
local control = ui.component(componentName, options)
local surface = ui.recipe(recipeName, options)
```

Do not use `component` or `recipe` merely to spell a known constructor. `ui.button { ... }` and `ui.settings { ... }` are shorter, easier for LuaLS to discover, and are the documented application path.

## Built-in recipes

### `dialog`

Builds framed dialog content with optional `title`, `body`, `content`/`children`, normal frame options, and H3UI traits. It owns structure only; mounting and dialog state remain yours.

```lua
ui.dialog {
    title = 'Import complete',
    body = 'Imported 47 records.',
}
```

### `confirmDialog`

Builds a framed dialog plus an action row. Each action may supply normal button options including `role`, `label`, `tone`, `classes`, `style`, and `onActivate`.

If `actions` is omitted while `onConfirm` or `onCancel` is provided, H3UI generates conventional Cancel and Confirm actions:

```lua
ui.confirmDialog {
    title = 'Delete save?',
    body = 'There is no undo.',
    confirmLabel = 'Delete',
    confirmTone = 'negative',
    onCancel = close,
    onConfirm = deleteSave,
}
```

### `settings`

Builds labelled fields from existing H3 controls. `fields` use the canonical control kinds `toggle`, `slider`, `numberInput`, `selector`, and `textInput`. Application state remains caller-owned.

```lua
ui.settings {
    title = 'General',
    fieldGap = 12,
    fields = {
        {
            label = 'Enabled',
            kind = 'toggle',
            value = enabled,
            onChange = setEnabled,
        },
        {
            label = 'Mode',
            kind = 'selector',
            items = modes,
            selected = selectedMode,
            onSelect = selectMode,
        },
    },
}
```

A field may also give `description`, text shown on a line of its own under the field, with `descriptionProps` as its properties; `labelExternal`, the external properties of the label; and `actions`, layouts placed after the control. A field of kind `custom` shows the `layout` it is given in place of a control.

### `settingsPage`

Shows described settings groups and stores what the player changes. Where `settings` lays fields out and leaves their values to you, `settingsPage` reads every value from the group's storage section and writes each change back at once. See [Settings a mod describes once](#settings-a-mod-describes-once).

```lua
ui.settingsPage {
    groups = { MusicSettings },
    size = util.vector2(900, 640),
}
```

| Field | Type | Description |
| --- | --- | --- |
| `groups` | table | Settings groups, written as below or already checked by `H3UI.describeSettings`. Required. |
| `size` | Vector2? | Size of the page in pixels. Defaults to 900 by 640. The page scrolls when its rows are taller. |
| `events`, `controlEvents` | table? | Events for the page's frame, and for every control beside its own. |
| `followFocus` | function? | Is given a function to call when another control gets focus, so that the page explains it. |

A page that `registerSettingsPage` draws follows focus by itself. One in a window of your own is told through the window's surface:

```lua
local follow

local page = ui.settingsPage {
    groups = { MusicSettings },
    followFocus = function(given) follow = given end,
}

ui.surface { onFocus = function(layout) follow(layout) end }
```

### `itemGrid`

Builds `grid` + `itemSlot` composition. Item descriptors are presentation data only; the recipe does not query or own inventory.
Pass `onActivate(item, index, layout)` once for collection-level activation; H3 dispatches it through the produced item layouts without creating one callback closure per item.

### `searchableList`

Builds `searchInput` + `list` + `listItem`. Because it mounts the results region in an internally isolated Element, create a child scope before invoking it:

```lua
local menuUi = I.H3UI.scope { element = function() return element end }
local listUi = menuUi.child()
local list = listUi.searchableList { items = items }
```

`I.H3UI.searchableList { ... }` and `I.H3UI.scope().searchableList { ... }` are rejected. The child scope owns the nested results Element and destroys it independently or with the surface scope. Pass `query`, `items`, and optionally a `text(item, index)` extractor. Search text is normalized once when the recipe is built; later query changes replace only the nested results Element, so the input keeps focus and the outer surface does not redraw. `onActivate(item, index, layout)` uses the same shared collection dispatch as `itemGrid`.

### `section`

Builds a semantic section with optional `header`, `title`, and right-aligned `secondary`, followed by a `divider` and `body`. Sections stretch across the available cross-axis by default so callers do not need to hand-wire Flex geometry for ordinary full-width rows. Supply body layouts through `content`, `children`, or the array part of the options table. The stable roles are `root`, `header`, `title`, `secondary`, `divider`, and `body`.

### `tabbedWindow`

Builds a window, tab strip, and only the selected page from each tab descriptor. Selection is controlled by `selected`; `onSelect` owns the state change and should rebuild the caller-owned surface.

```lua
ui.tabbedWindow {
    title = 'Preferences',
    selected = 1,
    tabs = {
        { label = 'General', content = generalPage },
        { label = 'Advanced', content = advancedPage },
    },
    onSelect = function(index, label)
        selectedPage = index
    end,
}
```

## Built-in tones

Built-in themes give semantic meaning to the normal text-bearing controls for these tones:

```text
accent  positive  negative  muted  link
```

Use a tone to describe meaning, not a literal color:

```lua
ui.button {
    label = 'Delete',
    tone = 'negative',
}
```

Themes may extend tone behavior through selectors.

## Appearance and registered themes

H3UI uses the appearance selected in the player's settings. Scripts describe UI structure and meaning; they do not select the active palette.

```lua
local H3UI = require('openmw.interfaces').H3UI
local util = require 'openmw.util'

H3UI.registerTheme {
    id = 'myMod:danger',
    name = 'Danger',
    description = 'A red-accented appearance.',
    author = 'My Mod',
    tokens = {
        color = {
            danger = util.color.rgb(1, 0.25, 0.2),
        },
    },
    rules = {
        {
            selector = {
                component = 'button',
                tone = 'negative',
                slot = 'label',
            },
            style = {
                props = {
                    textColor = H3UI.token('color.danger'),
                },
            },
        },
    },
}
```

Registration adds a preset to `Settings → H3UI → Appearance`. It does not select the preset and there is no public theme-selection function or compiled-theme table.

The built-in presets are `Morrowind`, `Starwind`, and `Custom`. Selecting a preset copies its palette into the player settings. Editing a color changes the selection to `Custom`; resetting restores the canonical Morrowind palette. The default is Morrowind, unless built-in Starwind content-file detection supplies another default.

The settings group uses the player section `SettingsPlayerH3UI`; its saved Custom palette lives separately in `SettingsPlayerH3UICustom`. The visible `theme` value is a registered theme ID or `custom`, and its color values are six-digit hexadecimal strings. Custom starts with the canonical Morrowind palette, keeps edits while presets are cycled, and is not reset when the visible settings group is reset. `chromeBorder` is the user-facing color for tintable H3UI chrome, while built-in themes provide their matching default through the same palette token. `menuTransparency` controls H3UI window backgrounds from transparent (`0.0`) to opaque (`1.0`) and defaults to `0.84`, matching OpenMW's default GUI setting. `chromeTransparency` independently controls the opacity of borders and frames and defaults to `1.0`. `textSizeNormal` defaults to `16`, matching OpenMW's default `font size`; `textSizeHeader` defaults to H3's `18`-pixel header size. Both can be configured independently in the H3UI settings page. The `enableDebugHotkeys` setting is disabled by default; enabling it allows F7 to cycle component demos and Shift+F7 to reload Lua.

H3UI frame components use a chrome source independent of the palette. `Theme default` honors the active theme's recommendation, `Theme textures` forces its declared texture paths, and `H3UI customizable` uses H3's namespaced grayscale textures and the configurable `Chrome border color`, with the grain picked through material family and material settings. A theme may declare arbitrary VFS paths under `chrome`; its frame resources are not tied to OpenMW template names. Themes may omit chrome and H3UI then falls back to its built-in resources. See the [H3UI chrome materials](@/h3lp_yours3lf/source/index.md) library for every shipped grain and its credits.

Theme IDs must be stable and unique. Namespaced IDs such as `myMod:theme` are recommended. A registered theme may use `extends` with another registered theme ID; otherwise it extends the built-in Morrowind rules internally. Token references are resolved against the final derived token set.

Unknown token paths, token cycles, unknown selector fields, unknown component names, and invalid style slots are errors rather than silent no-ops.

## Selectors

Selectors are explicit Lua data intended primarily for theme and recipe authors:

```lua
selector = {
    component = 'button',
    recipe = 'confirmDialog',
    role = 'confirm',
    selected = true,
    variant = 'primary',
    tone = 'negative',
    class = 'important',
    state = 'hover',
    slot = 'label',
}
```

All supplied fields must match. `class` tests membership in the component's class set. `selected` is a semantic boolean exposed by selectable components such as `listItem`, `itemSlot`, and `iconButton`; it is separate from index-valued component options such as `selector.selected` and `tabs.selected`. `slot` chooses a component style target and does not itself increase specificity.

H3 intentionally does not parse CSS selector strings and does not implement descendant, sibling, `nth-child`, or arbitrary tree selectors. Recipes expose `role` values so themes can target a component's job instead of incidental child positions.

`state` is theme-owned. Runtime state currently means generated `hover`, `pressed` and `focused` interaction state; application code does not set arbitrary instance state.

## Cascade

Matched rules apply from lower to higher precedence:

1. generic/component rules;
2. recipe/role rules;
3. `variant`, `tone`, or semantic `selected` rules;
4. class rules;
5. runtime state rules.

Inside one tier, a rule with more selector constraints wins; exact ties use later source order. Flat component options override theme-provided values, and explicit instance `style` is applied last.

A primitive's own defaults remain below the H3UI style cascade because the component builder receives resolved options and fills anything still absent.

## Style slots

A slot is a stable styling target exposed by a component adapter. Root slots generally support:

```lua
style = {
    root = {
        props = { ... },
        external = { ... },
        template = someTemplate,
    },
}
```

Generated subparts expose narrower slots when the component has a stable public option for them:

| Component | Extra slots |
| --- | --- |
| `bookFrame` | `title`, `background` |
| `button` | `label` |
| `iconButton` | `icon`, `label` |
| `itemSlot` | `icon`, `count` |
| `listItem` | `label`, `secondary` |
| `meter`, `slider` | `fill`, `empty` |
| `toggle` | `label` |
| `tooltip` | `text` |
| `window` | `background`, `caption`, `captionText` |
| `grid` | `row` |
| `tabs` | `button`, `selected`, `label`, `selectedLabel` |
| `selector` | `button`, `icon`, `label` |
| `searchInput` | `input` |

Use `H3UI.slots('button')` to inspect the registered slot names for a component.

Generated-child slots do not grant permission to traverse caller-owned custom content. If custom `content`/`children` replaces a generated label or text child, the corresponding slot may have no rendered target; H3 does not mutate the replacement tree on the theme's behalf.

## Inline style and `H3UI.UNSET`

Inline styles can address multiple slots and always apply after theme rules and ordinary component arguments:

```lua
ui.button {
    label = 'Wide',
    style = {
        root = {
            external = { grow = 1 },
        },
        label = {
            props = { textSize = 20 },
        },
    },
}
```

Use `H3UI.UNSET` when a later style must explicitly remove an inherited style key instead of replacing it with another value.

## Nine-slice frames

`H3UI.nineSlice` is an advanced framing primitive for theme and component work. It builds a resizable frame from one atlas region while returning ordinary OpenMW image layouts. `source` describes the complete source region and border thickness; `inset` places content inside a fixed inset from the frame edges.

```lua
local frame = H3UI.nineSlice {
    source = {
        path = 'textures/h3ui/h3ui_chrome.dds',
        offset = util.vector2(0, 0),
        size = util.vector2(516, 516),
        thickness = 2,
    },
    props = {
        size = util.vector2(320, 160),
    },
    inset = 2,
    content = require('openmw.ui').content {},
}
```

## Portable specs and documents

H3UI also exposes the constructor vocabulary without creating OpenMW layouts. `H3UI.spec()` returns a spec scope whose constructors produce plain declarative tables. In-memory specs may still contain runtime callbacks; `H3UI.document()` is the portability boundary that strips them:

```lua
local spec = H3UI.spec()

local root = spec.window {
    title = 'Inspector',
    children = {
        spec.column {
            spec.text 'Ready',
            spec.button {
                label = 'Delete',
                tone = 'negative',
            },
        },
    },
}
```

Wrap a root spec with `H3UI.document(root)` to produce the versioned interchange form. The current version is also exposed as `H3UI.DOCUMENT_VERSION`:

```lua
local document = H3UI.document(root)
-- document.h3ui == 1
```

Documents contain portable declarative data only. Lua functions, runtime-only fields such as `events`, `template`, `userData`, and `invalidate` (including those inside nested recipe descriptors), and engine objects without a portable representation are omitted. Non-finite numbers are rejected because they cannot cross a normal serialization boundary. H3 token references, `UNSET`, vectors, and colors are encoded into ordinary tables so the document can cross a serialization boundary. `H3UI.deserialize(document)` restores the root spec; `H3UI.resolve(document)` compiles either a document or a root spec into the current OpenMW layout. For mounted interactive documents, prefer `ui.resolve(document)` on the element-bound scope so semantic redraws use that scope. Omitted runtime behavior is intentionally not recoverable from the document; attach callbacks in application code when compiling or rebuilding an interactive surface.

This is the debugging and tooling boundary: normal game code uses the fast runtime constructors, while documentation tools and editors can preserve the same component and recipe language as data. The document format is versioned deliberately; unsupported versions fail instead of being guessed at. [Versions](@/h3lp_yours3lf/docs/concepts/resolved-layout.md#versions) says what changes the number.

## Resolved layouts

`H3UI.exportLayout(layout)` writes down what a finished layout hands the engine: every widget, image, colour and position, as plain data. `H3UI.encodeLayout(document)` turns that into JSON. The same layout always gives the same bytes.

```lua
local layout = H3UI.text 'Ready'
local json = H3UI.encodeLayout(H3UI.exportLayout(layout))
```

It is meant for programs that draw or compare H3UI outside the game. [The Resolved Layout Format](@/h3lp_yours3lf/docs/concepts/resolved-layout.md) describes the data, and when its version changes.

An export raises, naming the node, when the layout holds something the engine would not read there. That includes a texture made with `ui.texture`, because the engine does not say what a texture was made from. Make it with H3UI instead:

| Function | Result |
| --- | --- |
| `H3UI.texture(options)` | The texture `ui.texture(options)` would give, remembered so that it can be exported. |
| `H3UI.textureRegion(resource)` | The `path`, `offset` and `size` it was made from, or `nil` for a texture H3UI did not make. |

## Diagnostics

`H3UI.explain(spec)` accepts a root spec or versioned H3UI document and returns the resolved layout, a portable copy of the document, and selector traces:

```lua
local explanation = H3UI.explain {
    component = 'button',
    tone = 'negative',
    label = 'Delete',
}
```

Each traced component records its component, recipe identity, role, matched rules, resolved theme style, and inline style. Runtime-only fields are absent from `explanation.document`, so the diagnostic description can be stored or handed to tooling without serializing callbacks or engine objects. Use the trace when a theme rule does not appear to win the way you expect.
