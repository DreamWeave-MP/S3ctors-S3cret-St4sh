---
title: H3UI and Styling
description: Use one constructor facade for H3 components and recipes while keeping layout ownership explicit.
weight: 30
extra:
  kind: concept
---

H3UI is the application-facing UI surface for H3. The important design rule is simple:

> Application code should describe the interface it wants, not the module graph that happens to implement it.

Ordinary scripts therefore construct both primitive controls and higher-level recipes through the same object:

```lua
local I = require 'openmw.interfaces'
local ui = I.H3UI

return ui.window {
    title = 'My Mod',
    ui.column {
        gap = 8,
        ui.text 'Settings',
        ui.settings { fields = fields },
        ui.button {
            label = 'Apply',
            tone = 'positive',
            onActivate = apply,
        },
    },
}
```

Whether `button` is a primitive component and `settings` is a recipe is useful information to H3's resolver and theme engine. It is not ceremony every mod author should repeat.

## A construction-time compiler, not a widget runtime

H3UI resolves recipes and styles while constructing ordinary OpenMW layouts:

{{ schematic(data_path="data/schematics/h3ui-construction.json") }}

There is no virtual DOM, retained style graph, polling loop, or automatic root traversal. H3UI has one frame-end redraw queue in menu and player contexts: its idle `onFrame` path is an empty-queue check, while queued element-backed scopes are flushed after input processing.

The caller still owns application state and the mounted root. A scoped `element` resolver lets H3 redraw semantic mutations without exposing invalidation plumbing to ordinary component code. Any number of H3-owned invalidations produced for the same mounted root during one input frame collapse to at most one `Element:update()` on that frame's flush. Invalidations raised during a flush roll forward to the next frame. Use `ui.setChildren()` for localized structural replacement and rebuild the caller-owned root only when the structure genuinely changes. Ordinary components do not create Elements. A recipe that deliberately creates a nested Element must be invoked through a child scope, which owns and destroys that nested update domain.

## Components and recipes share one public path

The constructor facade deliberately hides require-spam:

```lua
ui.row {
    gap = 6,
    ui.text 'Name',
    ui.textInput { text = name, onChange = setName },
}
```

not:

```text
require row
require text
require textInput
assemble them manually
```

The low-level component modules still exist because H3 itself and recipe authors need them, but they are not the application-level teaching path.

String-based `ui.component(name, spec)` and `ui.recipe(name, spec)` remain available for dynamic or framework code. Known controls should use their named constructors so LuaLS and the documentation can expose their contracts directly.

## Structure, traits, presentation

A recipe owns **structure**: which H3 components are composed and how they nest.

A component spec carries **traits**: component name, recipe identity, role, variant, tone, and classes.

A theme owns **presentation**: rules target those meanings and write through public component style slots. The player settings supply the active palette.

This keeps ordinary application code semantic:

```lua
ui.button {
    role = 'deleteCharacter',
    tone = 'negative',
    label = 'Delete',
}
```

instead of hard-coding whichever literal color happens to represent destructive actions today.

## Why roles instead of tree selectors

A confirm-dialog recipe may currently build:

```text
bookFrame
└── content
    ├── message
    └── actions row
```

A theme should not encode that exact tree. It can target:

```lua
selector = {
    recipe = 'confirmDialog',
    role = 'actions',
}
```

The recipe can later wrap or rearrange the row without breaking a theme that cares about its meaning.

## Why style slots instead of child traversal

A button's generated label is an implementation detail, but `labelProps` is a stable styling surface. The adapter exposes it as the `label` slot:

```text
button.label → button option labelProps
```

Themes never search through arbitrary generated child indexes hoping to find the label. The same rule applies to slots such as `window.captionText`, `itemSlot.count`, and `listItem.secondary`.

## Why recipes do not own models

`itemGrid` composes item slots, but it is not an inventory system. `searchableList` owns a stable results subtree and can replace it while filtering, but it does not own query state or an application data model. `settings` composes controls, but it does not persist settings.

Recipes exist when recognizable semantic structure removes meaningful repeated assembly. They do not absorb application data models into H3.

That also sets the bar for adding recipes: if ordinary composition is already shorter and clearer, a new recipe is not justified.

## Why appearance is player-configured

H3 is shared by unrelated mods. A process-wide `setTheme()` would let one mod restyle another mod's interface. H3UI therefore has one player-owned appearance configuration, and every scope uses it:

```lua
local inventoryUi = H3UI.scope()
local journalUi = H3UI.scope()
```

Both use the same configured appearance while retaining independent recipes and invalidation behavior. Mods may register additional presets, but only the player settings select them.

## Runtime interaction state

Theme rules may target generated `hover`, `pressed` and `focused` states:

```lua
{
    selector = {
        component = 'button',
        slot = 'label',
        state = 'hover',
    },
    style = {
        props = {
            textColor = H3UI.token('color.textHover'),
        },
    },
}
```

H3UI applies hover on focus gain, pressed for the primary mouse button, and restores the previous generated style on focus loss or release. Runtime-state controls share one registry-level event dispatcher instead of allocating a fresh focus/press handler closure set per control, and H3 installs only the handlers needed by the states that actually compiled for that component. Explicit component options and inline style still win over theme state rules.

`focused` is focus navigation resting on the control. When more than one state applies, `pressed` wins, then `focused`, then `hover`. The built-in themes give every control that can take focus a `focused` rule, except `tabs`, which shows focus on its selected tab itself: a brighter label or text, a brighter fill on `slider`, and the selection frame on `itemSlot`. A theme with no `focused` rule for a control shows focus with its `hover` rule, so a theme written before the state existed still shows where focus is on anything that reacts to the pointer.

Application code does not set arbitrary component `state`. Semantic concepts belong to the components that actually implement them: `listItem`, `itemSlot`, and `iconButton` expose `selected`, while runtime `hover`/`pressed`/`focused` remains theme-owned.

## Reference fixtures are part of the API design process

H3's component test suite is intentionally split between two jobs:

- small diagnostic fixtures isolate engine invariants such as sizing, boundaries, event composition, and window geometry;
- application-grade reference fixtures exercise the public H3UI surface the way a real mod would.

The reference fixtures include a Morrowind-style Magic menu, an inventory/item-grid surface, and a tabbed mod configuration window. They are meant to remain readable and screenshot-worthy, not merely dense widget torture tests.

When a realistic fixture requires the same awkward structure repeatedly, that is evidence for a new component or recipe. This keeps the high-level API usage-driven instead of growing abstractions in the abstract.

## Boundaries

H3UI intentionally does not include:

- CSS strings or a CSS parser;
- arbitrary ancestor/descendant selectors;
- sibling or `nth-child` selectors;
- general inherited style properties;
- animation or transitions;
- a public theme-selection API or a global mutable active theme;
- caller-supplied arbitrary component state;
- retained application models.

See [H3UI](@/h3lp_yours3lf/docs/api/interfaces/h3ui.md) for the concrete API and [UI Layouts and Lifecycle](@/h3lp_yours3lf/docs/concepts/ui-components.md) for mounting and update ownership.

For the underlying OpenMW UI ownership model and the path from a primitive layout to a reusable recipe, see Cod3x's [UI: From Nothing to Something](@/cod3x/docs/getting-started/ui.md).
