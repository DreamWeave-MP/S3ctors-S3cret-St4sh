---
title: The Resolved Layout Format
description: What H3UI hands the engine, written as data that other programs can read.
weight: 40
extra:
  kind: concept
---

H3UI has two data formats.

- The **document format**, `h3ui = 1`, is a tree before theming. It says "a positive button labelled Apply".
- The **resolved layout format**, `h3ui_layout = 1`, is what comes out: every widget, image, colour and position the engine is given. This page defines it.

A program that draws H3UI outside the game reads the second. If it started from the first, it would need its own copy of H3UI's themes, frames and components.

The format is not a way to save an interface's state, and not a way to ship an interface without H3UI. Nothing reads it back into the engine.

## Making one

In the game, `I.H3UI.exportLayout(layout)` gives the document as a plain table, and `I.H3UI.encodeLayout(document)` its JSON. See [Resolved layouts](@/h3lp_yours3lf/docs/api/interfaces/h3ui.md#resolved-layouts).

With no game running, a command in the repository writes the layouts H3UI is tested with:

```sh
luajit tests/support/exportLayout.lua inventoryPanel morrowind
luajit tests/support/exportLayout.lua --list
```

The same files are kept in `tests/golden`, one folder per theme.

## The document

```json
{
  "conditions": {
    "screen": [1920, 1080],
    "textSize": { "header": 18, "normal": 16 },
    "transparency": { "chrome": 1, "menu": 0.84 }
  },
  "h3ui_layout": 1,
  "root": { "type": "Text", "props": { "text": "Hello" } },
  "textures": [],
  "theme": "morrowind"
}
```

| Field | Description |
| --- | --- |
| `h3ui_layout` | The format's version: 1. A reader refuses any other. |
| `theme` | The id of the theme the layout was resolved with, or `custom`. |
| `conditions` | The size of the screen the windows were laid out on, in the interface's own pixels, and the player's text sizes and opacities. |
| `textures` | Every texture region the layout uses, each listed once, in the order the tree first uses them. |
| `root` | The outermost node. |

## Nodes

A node is one widget. Its vocabulary is the engine's own, so a key here can be looked up in `components/lua_ui`.

| Field | Description |
| --- | --- |
| `type` | `Widget`, `Flex`, `Image`, `Text`, `TextEdit` or `Container`. Always present. |
| `name` | The name the layout gave it, if any. |
| `layer` | The layer an Element is on. Only the root node has one. |
| `props` | The widget's properties. |
| `external` | What the node tells its parent: `grow`, `stretch` and `slot`. |
| `template` | The nodes its template added, in order. |
| `content` | Its own children, in order. |
| `interactive` | The names of the events it listens for, sorted. |
| `element` | `true` for a node that is the root of a nested Element. |

A field with nothing in it is left out.

### Templates

A template's properties are merged into the node, and the node's own win, as in the engine. Its type becomes the node's.

A template's children are **not** merged into `content`, because the engine treats the two differently:

- A node's children go inside the template node marked `slot`, or straight into the node when there is none. When templates nest, the slot is found the same way inside the marked node.
- In a `Container`, the template's children are sized against the room the content takes. The content's children have no size to be relative to.

### Nested Elements

An Element inside a layout is written as its own layout, marked `element`. The engine redraws it apart from the layout around it, and gives it the same place on screen.

### Events

Functions are not data, so a node says only which events it listens for: `focusGain`, `focusLoss`, `keyPress`, `keyRelease`, `mouseClick`, `mouseDoubleClick`, `mouseMove`, `mousePress`, `mouseRelease`, `mouseWheel` and `textInput`, and `textChanged` for a `TextEdit`.

### Paths

A node is named by the way to it from the root: `/` is the root, `/content/0/template/2` the third template node of its first child. Indices start at 0. Paths are not written in the document.

## Properties

These are all the properties there are. One the engine does not read for that widget type cannot be exported, and neither can `cursor`, which takes a cursor image and has no form here.

Every type has `alpha`, `anchor`, `ignorePointerEvents`, `inheritAlpha`, `padding`, `pointer`, `position`, `propagateEvents`, `relativePosition`, `relativeSize`, `size` and `visible`.

| Type | Also has |
| --- | --- |
| `Flex` | `align`, `arrange`, `autoSize`, `gap`, `horizontal`, `wrap` |
| `Image` | `color`, `resource`, `tileH`, `tileV` |
| `Text` | `autoSize`, `multiline`, `readOnly`, `text`, `textAlignH`, `textAlignV`, `textColor`, `textShadow`, `textShadowColor`, `textSize`, `wordWrap` |
| `TextEdit` | `autoSize`, `multiline`, `readOnly`, `text`, `textAlignH`, `textAlignV`, `textColor`, `textSize`, `wordWrap` |

A property that is left out has the engine's default. The exporter does not add defaults or drop a value for being one.

## Values

| Kind | Written as | Used by |
| --- | --- | --- |
| Vector | `[x, y]` | `anchor`, `position`, `relativePosition`, `relativeSize`, `size` |
| Padding | `[left, top, right, bottom]` | `padding` |
| Colour | `[r, g, b, a]`, each 0 to 1 | `color`, `textColor`, `textShadowColor` |
| Texture | Its index in `textures`, from 0 | `resource` |
| Alignment | `"Start"`, `"Center"` or `"End"` | `align`, `arrange`, `textAlignH`, `textAlignV` |

Everything else is a plain number, boolean or string.

A texture is `{ "path": "...", "offset": [x, y], "size": [w, h] }`, in the image's own pixels. A size of 0 means the image's full width or height.

## Bytes

The same layout always gives the same bytes, on LuaJIT and on Luau:

- Keys are sorted, and nothing is indented.
- Numbers are written with nine significant digits, which is enough to give back the 32-bit float the engine keeps. Negative zero is written as 0. Infinities and not-a-number are refused.
- Text is UTF-8. Only `"`, `\`, and control characters are escaped.

## What cannot be exported

Each of these is an error that names the path:

- a property, layout key, external value or event the engine does not read there;
- a value of the wrong kind, or an engine object the format has no form for;
- a texture made without `H3UI.texture`, because the engine does not say what a texture was made from;
- a layout that contains itself.

A layout used in two places is written twice.

## Versions

Both formats carry one whole number, and each has its own. H3UI reads the current version of each and refuses every other, older ones too, instead of guessing.

`h3ui_layout` goes up when a reader of the current version could fail on a new document or draw it wrong:

- a field, widget type, property, event or kind of value is added, removed or renamed;
- something keeps its name but changes its meaning, its units or how it is written;
- the bytes for the same layout change.

Readers refuse what they do not know, so adding counts as much as removing. A theme that looks different, or a component built from other widgets, does not change the version. Old documents are not converted: export the layout again.

`h3ui` goes up when a document already written would be refused or would mean something else:

- the shape of the document, or how a vector, colour, token or `UNSET` is written, changes;
- a component, recipe or option is removed or renamed, or changes its meaning.

A new component, recipe or option does not change it. An older H3UI refuses a component it does not have, by name.

These documents may be written by hand or kept by other programs, so a release that raises `h3ui` says in its notes what changed and how to rewrite an old one.
