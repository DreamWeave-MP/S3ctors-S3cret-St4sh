---@meta
---@module 'scripts.h3.types'

-- Central LuaLS type declarations for the complete H3/H3UI subsystem.
-- This file is metadata-only and is intentionally never required at runtime.

---@alias H3.UserData nil|boolean|number|string|userdata|function|thread|table

---@alias H3ComponentTest.DemoName
---| 'magicMenu'
---| 'inventoryPanel'
---| 'applicationForm'
---| 'statsWindow'
---| 'inventoryWindow'
---| 'spellWindow'
---| 'containerWindow'
---| 'dialogueWindow'
---| 'appearanceCoverage'
---| 'boundaries'
---| 'controlStates'
---| 'eventComposition'
---| 'relativeSizing'
---| 'windowGeometry'

---@alias H3UI.ComponentConstructor fun(options?: table|string|number, height?: number): openmw.ui.Layout

---@alias H3UI.CacheKeyValue nil|boolean|number|string|userdata|table

---@alias H3UI.ChromeResource H3UI.ChromeFrame|string|H3UI.TextureRegion

---@alias H3UI.ChromeTexture H3UI.ChromeFrame|H3UI.TextureRegion|openmw.ui.TextureResource|string

---@alias H3UI.ChromeSource 'auto'|'theme'|'h3ui'

---@alias H3UI.ComponentDefinitions table<string, H3UI.ComponentDefinition>

---@alias H3UI.DialogBody string|number|openmw.ui.Layout|openmw.ui.Layout[]

---@alias H3UI.DocumentInputValue H3.UserData

---@alias H3UI.DocumentValue nil|boolean|number|string|table|userdata

---@alias H3UI.InputBindingDevice 'keyboard'|'mouse'|'controller'

---@alias H3UI.ItemGridItem H3UI.ItemSlotOptions|openmw.ui.Layout

---@alias H3UI.CompiledRuntimeStyles table<string, H3UI.StateDeltaList>

---@alias H3UI.LuaValue H3.UserData

---@alias H3UI.RuntimeEventHandler fun(event?: openmw.ui.MouseEvent, layout: openmw.ui.Layout): boolean?

---@alias H3UI.SelectionDeltaList table

---@alias H3UI.SelectionValueMap table<table, table<string, H3UI.LuaValue>>

---@alias H3UI.StateDeltaList table

---@alias H3UI.Palette table<string, string>

---@alias H3UI.ParityReconstruction fun(entry: H3UI.ParityManifestEntry, scope?: table, hooks?: H3UI.ParityLive): openmw.ui.Layout

---@alias H3UI.ParityVariant 'baseline'|'vanilla'|'h3'

---@alias H3UI.Recipe fun(ctx: H3UI.RecipeContext, spec: table): openmw.ui.Layout

---@alias H3UI.RecipeConstructor fun(options?: table): openmw.ui.Layout

---@alias H3UI.RecipeItem string|number|table|openmw.ui.Layout

---@alias H3UI.SettingValue nil|boolean|number|string|table

---@alias H3UI.SearchableListItem string|number|H3UI.ListItemOptions|openmw.ui.Layout

---@alias H3UI.SettingsField H3UI.SettingsToggleField|H3UI.SettingsSliderField|H3UI.SettingsNumberInputField|H3UI.SettingsSelectorField|H3UI.SettingsTextInputField|H3UI.SettingsCustomField

---@alias H3UI.Spec table Plain declarative component or recipe spec.

---@alias H3UI.StyleMap table<string, H3UI.Style>

---@alias H3UI.TokenScalar boolean|number|string|openmw.ui.TextureResource|openmw.util.Color|openmw.util.Vector2

---@alias H3UI.TokenDefinition H3UI.TokenReference|H3UI.TokenScalar|table<string, H3UI.TokenDefinition>

---@alias H3UI.TokenResolvable H3UI.TokenReference|H3UI.TokenValue

---@alias H3UI.TokenValue H3UI.TokenScalar|table

---@alias H3UI.VanillaPair [string, string] A MyGUI Property or UserString: key, then value.

---@class H3.BookFrameOptions
---@field backgroundProps? table
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field name? string
---@field props? table
---@field template? openmw.ui.Template
---@field title? string
---@field titleProps? table
---@field userData? H3.UserData

---@class H3.BoxOptions
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field name? string
---@field padding? number
---@field props? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.ButtonOptions
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field label? string
---@field labelProps? table
---@field name? string
---@field onActivate? fun(event: openmw.ui.MouseEvent, layout: openmw.ui.Layout): boolean?
---@field padding? number Uniform slot inset in pixels. Defaults to roomy button padding.
---@field props? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.CaptionOptions
---@field closable? boolean
---@field closeLabel? string
---@field closeProps? table
---@field events? table
---@field external? table
---@field height? number
---@field name? string
---@field onClose? fun()
---@field onPin? fun(pinned: boolean)
---@field onPointer? fun() Told when a button in it has a new color under the pointer. H3UI redraws on it.
---@field pinnable? boolean
---@field pinned? boolean
---@field pinProps? table
---@field props? table
---@field text? string
---@field textProps? table
---@field userData? H3.UserData

---@class H3.CollapsibleContent: openmw.ui.Content
---@field body? openmw.ui.Layout

---@class H3.CollapsibleOptions
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field collapsedPrefix? string
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field expanded? boolean
---@field expandedPrefix? string
---@field external? table
---@field headerLabelProps? table
---@field headerProps? table
---@field name? string
---@field onToggle? fun(expanded: boolean)
---@field props? table
---@field title string
---@field userData? H3.UserData

---@class H3.ColumnOptions
---@field [integer] openmw.ui.LayoutOrElement
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field gap? number
---@field name? string
---@field props? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.ContainerOptions
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field name? string
---@field props? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.DividerOptions
---@field color? openmw.util.Color Defaults to the active H3UI chrome-border color.
---@field events? table
---@field external? table
---@field length? number Fixed length. Omit to stretch across the parent on the divider axis.
---@field name? string
---@field orientation? 'horizontal'|'vertical' Defaults to `horizontal`.
---@field props? table
---@field textured? boolean Draws the theme's thin border texture instead of a flat line.
---@field thickness? number Defaults to `1`, or to the thickness of the border with `textured`.
---@field userData? H3.UserData

---@class H3.EngineUserdata
---@field __type? H3UI.RuntimeTypeDescriptor LuaJIT builds only; Luau names the type through typeof.

---@class H3.GridOptions: H3.CollectionScrollOptions
---@field rowHeight? number Height every row shares; required with `scroll`.
---@field columnGap? number
---@field columns? integer
---@field events? table
---@field external? table
---@field items? openmw.ui.LayoutOrElement[]
---@field name? string
---@field props? table
---@field rowGap? number
---@field rowProps? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.HeadBlockOptions
---@field events? table
---@field external? table
---@field height? number
---@field name? string
---@field props? table
---@field userData? H3.UserData

---@class H3.IconButtonOptions
---@field events? table
---@field external? table
---@field gap? number
---@field iconProps? table
---@field label? string
---@field labelProps? table
---@field name? string
---@field onActivate? fun(event: openmw.ui.MouseEvent, layout: openmw.ui.Layout): boolean?
---@field props? table
---@field resource? openmw.ui.TextureResource|openmw.ui.TextureResourceOptions
---@field selected? boolean Highlight the button using the active theme color.
---@field selectionProps? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.ImageOptions
---@field events? table
---@field external? table
---@field name? string
---@field props? table
---@field resource? openmw.ui.TextureResource|openmw.ui.TextureResourceOptions
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---One end of a drag: the slot's `name` and `userData`, as the application gave them.
---@class H3UI.DragSlot
---@field name? string
---@field userData? H3.UserData

---@class H3UI.DragRecord
---@field acceptsDrop? boolean|fun(source: H3UI.DragSlot, target: H3UI.DragSlot): boolean
---@field draggable boolean
---@field iconSize? openmw.util.Vector2
---@field onDragEnd? fun(source: H3UI.DragSlot, target?: H3UI.DragSlot): nil
---@field onDragStart? fun(source: H3UI.DragSlot): boolean?
---@field onDrop? fun(source: H3UI.DragSlot, target: H3UI.DragSlot): nil
---@field resource? openmw.ui.TextureResource|openmw.ui.TextureResourceOptions
---@field slot H3UI.DragSlot

---@class H3UI.DragPress
---@field layout openmw.ui.Layout
---@field position openmw.util.Vector2
---@field record H3UI.DragRecord

---@class H3UI.DragState
---@field carried boolean Picked up by intent, not by the pointer.
---@field dropping boolean The button was let go and the slot under the pointer has not answered yet.
---@field icon? openmw.ui.Element
---@field layout openmw.ui.Layout The slot the drag began in.
---@field record H3UI.DragRecord

---@class H3.ItemSlotOptions
---@field acceptsDrop? boolean|fun(source: H3UI.DragSlot, target: H3UI.DragSlot): boolean Whether this slot takes a drop. Without it a slot with `onDrop` takes every drop. A function must return true to take one.
---@field draggable? boolean The slot's contents can be dragged to another slot.
---@field onDragEnd? fun(source: H3UI.DragSlot, target?: H3UI.DragSlot): nil Called on the slot a drag began in when it ends. `target` is the slot that took the drop, or nil when none did.
---@field onDragStart? fun(source: H3UI.DragSlot): boolean? Called when a drag begins. Return false to refuse it.
---@field onDrop? fun(source: H3UI.DragSlot, target: H3UI.DragSlot): nil Called on the slot that took a drop. The application moves the item.
---@field count? string|number
---@field countProps? table
---@field events? table
---@field external? table
---@field iconProps? table
---@field name? string
---@field onActivate? fun(event: openmw.ui.MouseEvent, layout: openmw.ui.Layout): boolean?
---@field props? table
---@field resource? openmw.ui.TextureResource|openmw.ui.TextureResourceOptions
---@field selected? boolean Highlight the slot using the active theme color.
---@field selectionProps? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.ListItemOptions
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field label? string
---@field labelProps? table
---@field name? string
---@field onActivate? fun(event: openmw.ui.MouseEvent, layout: openmw.ui.Layout): boolean?
---@field props? table
---@field secondary? string|number Right-aligned secondary value for list rows.
---@field secondaryProps? table
---@field selected? boolean Use the active theme color and full-row selection semantics.
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.CollectionScrollOptions
---@field buttonEndProps? table
---@field buttonStartProps? table
---@field itemCount? integer Number of items when `renderItem` builds them.
---@field offset? number Initial scroll offset in pixels.
---@field onScroll? fun(offset: number)
---@field overscan? integer Rows built beyond each end of the view when `renderItem` is set. Defaults to 4.
---@field renderItem? fun(index: integer): openmw.ui.Layout Builds one item on demand, so only the rows in view exist.
---@field scroll? boolean Put the rows in a scroll container. Requires `props.size` and the row height.
---@field step? number Pixels moved by one wheel notch. Defaults to two rows.
---@field thumbProps? table
---@field trackProps? table
---@field viewportProps? table

---@class H3.CollectionScroller: H3.ScrollController
---@field builtRange fun(): integer, integer First and last row built when rows are built on demand.
---@field rowCount fun(): integer
---@field windowed boolean Whether rows are built on demand.
---@field refresh fun() Rebuilds the rows in view after the data behind `renderItem` changed.
---@field reveal fun(index: integer): boolean Scrolls just far enough to show a row. Returns whether it moved.
---@field rowAt fun(index: integer): openmw.ui.LayoutOrElement? The row's layout, if it is built.
---@field setItemCount fun(count: integer) Changes the number of items and rebuilds the rows in view.
---@field setItems fun(items: openmw.ui.LayoutOrElement[]) Replaces the rows of a list that was given its items.

---@class H3.ScrollBodySpec
---@field body openmw.ui.Layout The Flex that lays the rows out.
---@field gap? number
---@field hoverRows? boolean Whether a row is the thing the pointer hovers.
---@field renderRow? fun(index: integer): openmw.ui.Layout
---@field rootProps table
---@field rowCount? integer Asserted by the helper.
---@field rowHeight? number|fun(index: integer): number Asserted by the helper.
---@field rows? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field rowsFor? fun(itemCount: integer): integer

---@class H3.ListOptions: H3.CollectionScrollOptions
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field itemHeight? number|fun(index: integer): number Height every row shares, or the height of each; required with `scroll`.
---@field items? openmw.ui.LayoutOrElement[]
---@field name? string
---@field props? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.MeterOptions
---@field emptyProps? table
---@field events? table
---@field external? table
---@field fillProps? table
---@field max? number
---@field name? string
---@field props? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData
---@field value? number

---@class H3.NumberInputOptions
---@field events? table
---@field external? table
---@field integer? boolean
---@field max? number
---@field min? number
---@field name? string
---@field onChange? fun(value: number)
---@field onCommit? fun(value: number)
---@field props? table
---@field step? number
---@field template? openmw.ui.Template
---@field userData? H3.UserData
---@field value? number

---@class H3.PinButtonOptions
---@field events? table
---@field external? table
---@field name? string
---@field onToggle? fun(pinned: boolean)
---@field pinned? boolean
---@field props? table
---@field userData? H3.UserData

---@class H3.RowOptions
---@field [integer] openmw.ui.LayoutOrElement
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field gap? number
---@field name? string
---@field props? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.Runtime
---@field isLuaJIT boolean
---@field isLuau boolean
---@field userdataType H3.UserdataTypeNames
---@field userdataTypeName fun(value: userdata|H3.EngineUserdata|openmw.core.Spell): string?

---@class H3.SearchInputOptions
---@field bordered? boolean
---@field clearable? boolean
---@field clearLabel? string
---@field events? table
---@field external? table
---@field gap? number
---@field inputEvents? table
---@field inputExternal? table
---@field inputProps? table
---@field name? string
---@field onChange? fun(value: string, layout: openmw.ui.Layout): boolean?
---@field onCommit? fun(value: string, layout: openmw.ui.Layout): boolean? Runs when editing focus is released.
---@field onPointer? fun() Told when a button in it has a new color under the pointer. H3UI redraws on it.
---@field props? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData
---@field value? string

---@class H3.SelectorItem
---@field label string
---@field value? H3.UserData

---@class H3.SelectorOptions
---@field buttonProps? table
---@field emptyLabel? string
---@field events? table
---@field external? table
---@field iconProps? table
---@field items? (string|H3.SelectorItem)[]
---@field labelProps? table
---@field labelTemplate? openmw.ui.Template
---@field name? string
---@field onSelect? fun(index: number, item: string|H3.SelectorItem)
---@field props? table
---@field selected? number
---@field userData? H3.UserData
---@field wrap? boolean Whether the arrows go from either end to the other. Off by default.

---@class H3.ScrollController
---@field content openmw.ui.Layout The widget that holds the scrolled children.
---@field horizontal boolean
---@field maxOffset fun(): number
---@field reveal fun(start: number, length: number): boolean Scrolls just far enough to show a span of the content. Returns whether the offset changed.
---@field offset fun(): number
---@field scrollTo fun(offset: number): boolean Clamps, moves and calls `onScroll`. Returns whether the offset changed.
---@field setContentSize fun(length: number) Changes the content length, clamps the offset and calls `onScroll`.

---@class H3.ScrollOptions
---@field buttonEndProps? table
---@field buttonStartProps? table
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field contentSize number Length of the content along the scroll direction, in pixels.
---@field direction? 'vertical'|'horizontal' Defaults to vertical.
---@field events? table
---@field external? table
---@field name? string
---@field offset? number Initial scroll offset in pixels; clamped to the content.
---@field onScroll? fun(offset: number)
---@field props table Requires `size` in pixels.
---@field step? number Pixels moved by one wheel notch or arrow press. Defaults to 36.
---@field template? openmw.ui.Template
---@field thumbProps? table
---@field trackProps? table
---@field userData? H3.UserData
---@field viewportProps? table

---@class H3.SliderOptions
---@field emptyProps? table
---@field events? table
---@field external? table
---@field fillProps? table
---@field max? number
---@field min? number
---@field name? string
---@field onChange? fun(value: number)
---@field props? table
---@field step? number
---@field template? openmw.ui.Template
---@field trackWidth? number Width used to map pointer offsets when the track is relatively sized.
---@field userData? H3.UserData
---@field value? number

---@class H3.SpacerOptions
---@field events? table Optional event callbacks table.
---@field external? table Optional external properties table. When present, takes precedence over `grow`/`stretch`.
---@field grow? number Convenience: if `external` is nil, sets `external.grow`. Ignored when `external` is provided.
---@field height? number Convenience height used when `props.size` is absent; defaults to `width`.
---@field name? string Optional layout name for lookup from Content.
---@field props? table Optional widget properties (e.g. `size = vector2(8, 8)`).
---@field stretch? number Convenience: if `external` is nil, sets `external.stretch`. Ignored when `external` is provided.
---@field template? openmw.ui.Template Optional widget template.
---@field userData? H3.UserData Arbitrary user data attached to the returned layout.
---@field width? number Convenience width used when `props.size` is absent; defaults to `0` when only `height` is supplied.

---@class H3.TabItem
---@field label string
---@field value? H3.UserData

---@class H3.TabsOptions
---@field buttonProps? table
---@field events? table
---@field external? table
---@field items? (string|H3.TabItem)[]
---@field joined? boolean Draws the tabs as equal cells of one thinly framed box; requires `props.size`.
---@field labelProps? table
---@field name? string
---@field onPointer? fun() Told when a button in it has a new color under the pointer. H3UI redraws on it.
---@field onSelect? fun(index: number, item: string|H3.TabItem)
---@field props? table
---@field selected? number
---@field selectedLabelProps? table
---@field selectedPrefix? string Put before the selected tab's label. Nothing by default.
---@field selectedProps? table
---@field selectedSuffix? string
---@field userData? H3.UserData

---@class H3.TextInputOptions
---@field events? table
---@field external? table
---@field name? string
---@field onChange? fun(value: string, layout: openmw.ui.Layout): boolean?
---@field onCommit? fun(value: string, layout: openmw.ui.Layout): boolean? Runs when editing focus is released.
---@field props? table
---@field template? openmw.ui.Template
---@field text? string
---@field userData? H3.UserData

---@class H3.TextOptions
---@field events? table
---@field external? table
---@field name? string
---@field props? table
---@field template? openmw.ui.Template
---@field text? string|number
---@field userData? H3.UserData

---@class H3.ToggleOptions
---@field events? table
---@field external? table
---@field label? string
---@field labelProps? table
---@field name? string
---@field offLabel? string
---@field onChange? fun(value: boolean, layout: openmw.ui.Layout)
---@field onLabel? string
---@field props? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData
---@field value? boolean

---@class H3.TooltipOptions
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field name? string
---@field props? table
---@field template? openmw.ui.Template
---@field text? string
---@field textProps? table
---@field userData? H3.UserData

---@class H3.UserdataTypeNames
---@field Color string
---@field Spell string
---@field Vector2 string
---@field Vector3 string
---@field Vector4 string

---@class H3.WidgetOptions
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field name? string
---@field props? table
---@field template? openmw.ui.Template
---@field userData? H3.UserData

---@class H3.WindowOptions
---@field backgroundProps? table
---@field captionHeight? number
---@field captionProps? table
---@field captionTextProps? table
---@field children? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field clampToScreen? boolean
---@field closable? boolean
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field innerBorder? boolean Adds the vanilla-style inner border below the caption; enabled by default.
---@field layer? string UI layer used when the component owns/creates a window element.
---@field maxSize? openmw.util.Vector2
---@field minSize? openmw.util.Vector2
---@field movable? boolean
---@field name? string
---@field onClose? fun()
---@field onMove? fun(position: openmw.util.Vector2)
---@field onPin? fun(pinned: boolean)
---@field onPointer? fun() Told when a button in it has a new color under the pointer. H3UI redraws on it.
---@field onResize? fun(size: openmw.util.Vector2, position: openmw.util.Vector2)
---@field padding? number Empty space between the frame and the body on all four sides. Defaults to `8`.
---@field pinnable? boolean
---@field pinned? boolean
---@field position? openmw.util.Vector2
---@field props? table
---@field referenceSize? openmw.util.Vector2|fun(layout: openmw.ui.Layout): openmw.util.Vector2 Parent or layer size used for clamping.
---@field resizable? boolean
---@field resizeHandle? number
---@field size? openmw.util.Vector2
---@field template? openmw.ui.Template
---@field title? string
---@field userData? H3.UserData

---@class H3ComponentTest.ApplicationFormState
---@field defaultFilter string
---@field enabled boolean
---@field initialized? boolean
---@field intensity number
---@field pageSize number
---@field searchQuery string
---@field selectedMode integer
---@field selectedPage integer
---@field showExperimental boolean
---@field unsafeMode boolean

---@class H3ComponentTest.InventoryGridItem
---@field count integer
---@field iconProps table
---@field name string
---@field props table
---@field resource openmw.ui.TextureResourceOptions
---@field selected boolean

---@class H3ComponentTest.InventoryItem
---@field category string
---@field color openmw.util.Color
---@field condition? number
---@field count integer
---@field maxCondition? number
---@field name string
---@field value number
---@field weight number

---@class H3ComponentTest.InventoryState
---@field category string
---@field counts table<string, integer>
---@field equipped table<string, boolean?>
---@field query string
---@field selected? string

---@class H3ComponentTest.MagicActivation
---@field callback openmw.async.Callback
---@field targets table<openmw.ui.Layout, H3ComponentTest.MagicEntry>

---@class H3ComponentTest.MagicEntry
---@field name string
---@field secondary? string

---@class H3ComponentTest.MagicState
---@field deleted table<string, boolean>
---@field query string
---@field selected? string

---@class H3ComponentTest.Options
---@field layer? string Root UI layer. Defaults to `Windows` for in-game console use.
---@field position? openmw.util.Vector2 Optional diagnostic-shell position.
---@field replace? boolean Destroy an existing owned root before creating a new one.
---@field shell? 'window'|'box' Use a plain box shell for diagnostic fixtures.
---@field size? openmw.util.Vector2 Optional diagnostic-shell size.

---@class H3UI: H3UI.ConstructorSurface
---@field DOCUMENT_VERSION integer Portable document format version.
---@field UNSET table Explicit style-removal sentinel.
---@field deserialize fun(document: H3UI.Document): H3UI.Spec
---@field document fun(root: H3UI.Spec): H3UI.Document
---@field encodeLayout fun(document: H3UI.LayoutDocument): string The JSON of an exported layout; the same layout always gives the same bytes.
---@field explain fun(spec: H3UI.Spec|H3UI.Document): table
---@field exportLayout fun(layout: openmw.ui.LayoutOrElement): H3UI.LayoutDocument Writes down what a layout hands the engine, as plain data in the resolved layout format.
---@field nineSlice fun(options: H3UI.NineSliceOptions): openmw.ui.Layout
---@field registerTheme fun(spec: H3UI.ThemeRegistration)
---@field resolve fun(spec: H3UI.Spec|H3UI.Document): openmw.ui.Layout
---@field describeSettings fun(description: H3UI.SettingsGroupOptions): H3UI.SettingsGroupDescription Checks a settings group written as data; a mistake raises, naming the field.
---@field registerSettingsPage fun(options: H3UI.SettingsPageRegistration) Registers a mod's settings groups with the engine and adds an H3UI page for them. Menu scripts only.
---@field scope fun(options?: H3UI.ScopeOptions): H3UI.Scope
---@field slots fun(component: string): string[]
---@field spec fun(): H3UI.SpecScope Returns the same constructor vocabulary backed by portable specs instead of OpenMW layouts.
---@field texture fun(options: openmw.ui.TextureResourceOptions): openmw.ui.TextureResource Makes a texture that `exportLayout` can write down.
---@field textureRegion fun(resource: openmw.ui.TextureResource): H3UI.TextureRegion? What a texture `texture` made was made from; nil for any other.

---@class H3UI.ActivationBinding
---@field callback? function|openmw.async.Callback
---@field index integer
---@field item H3UI.RecipeItem

---@class H3UI.ActivationState
---@field callback openmw.async.Callback
---@field targets table<openmw.ui.Layout, H3UI.ActivationBinding>

---@class H3UI.AppearanceChoice An appearance setting picked from a list.
---@field items fun(): H3UI.StringSelectorItem[]
---@field current fun(): string
---@field select fun(value: string, store: fun(value: string))

---@class H3UI.AppearanceState
---@field active? H3UI.Theme
---@field customSection openmw.storage.MutableStorageSection
---@field initialized boolean
---@field lastPresetId? string
---@field pendingTheme? H3UI.PendingTheme
---@field registry H3UI.Registry
---@field section openmw.storage.MutableStorageSection
---@field themes table<string, H3UI.ThemeEntry>
---@field themeUpdateScheduled boolean

---@class H3UI.BookFrameOptions: H3.BookFrameOptions, H3UI.ComponentOptions

---@class H3UI.BoxOptions: H3.BoxOptions, H3UI.ComponentOptions

---@class H3UI.BuiltinTheme
---@field id string
---@field spec H3UI.ThemeSpec
---@field theme H3UI.Theme

---@class H3UI.ButtonOptions: H3.ButtonOptions, H3UI.ComponentOptions

---@class H3UI.ChromeAssetFrameSet
---@field button H3UI.ChromeFrame
---@field caption H3UI.ChromeFrame
---@field pinDown H3UI.ChromeFrame
---@field pinUp H3UI.ChromeFrame
---@field thick H3UI.ChromeFrame
---@field thin H3UI.ChromeFrame

---@class H3UI.ChromeFrame
---@field bottom? string
---@field bottomLeft? string
---@field bottomRight? string
---@field center? boolean|string Atlas center flag or legacy center texture path.
---@field left? string
---@field offset? openmw.util.Vector2 Atlas region offset.
---@field parts? table<string, H3UI.TextureRegion>
---@field path? string Atlas texture path.
---@field right? string
---@field size? openmw.util.Vector2 Atlas region size.
---@field sourceBorder? table Atlas source margins, defaulting to thickness.
---@field thickness number
---@field tintable? boolean
---@field top? string
---@field topLeft? string
---@field topRight? string

---@class H3UI.ChromeFrameOptions
---@field alpha? number
---@field backgroundProps? table
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field contentProps? table
---@field events? table
---@field external? table
---@field inset? number
---@field name? string
---@field props? table
---@field skin H3UI.ChromeFrame
---@field tint? openmw.util.Color
---@field type? openmw.ui.WidgetType
---@field userData? H3.UserData

---@class H3UI.ChromeSpec
---@field caption? H3UI.ChromeFrame
---@field frame? table<string, H3UI.ChromeFrame>
---@field pin? table<string, H3UI.ChromeFrame>
---@field preferredSource? 'theme'|'h3ui'
---@field scroll? table<string, string|H3UI.TextureRegion>

---@class H3UI.CollapsibleOptions: H3.CollapsibleOptions, H3UI.ComponentOptions

---@class H3UI.ColorLikeUserdata: H3.EngineUserdata
---@field asHex fun(self: H3UI.ColorLikeUserdata): string

---@class H3UI.ColorRendererArgument
---@field key string

---@class H3UI.ColumnOptions: H3.ColumnOptions, H3UI.ComponentOptions
---@field gap? number|H3UI.TokenReference

---@class H3UI.CompiledThemeRule: H3UI.ThemeRule
---@field order integer
---@field slot string
---@field specificity integer
---@field tier integer

---@class H3UI.ComponentAdapter: H3UI.ComponentDefinition

---@class H3UI.ComponentDefinition
---@field _styledOptions? table<string, boolean>
---@field _targetMarkers? table<string, boolean>
---@field builder fun(options: table): openmw.ui.Layout
---@field contentTarget? fun(layout: openmw.ui.Layout): openmw.ui.Layout Names the layout that holds the children when the root does not.
---@field controller? fun(layout: openmw.ui.Layout): table? Returns the handle that drives a built layout.
---@field focusable? boolean Whether layouts of this component can take focus.
---@field focusAt? string Name of the child whose place the control takes in focus order, when it holds other controls.
---@field rows? fun(layout: openmw.ui.Layout): openmw.ui.Layout?, H3UI.FocusRows? Names the body of a collection and its rows.
---@field invalidateOn? string|string[]
---@field isPublic? boolean
---@field runtimeState? boolean
---@field selectable? boolean
---@field slots table<string, H3UI.ComponentSlot>

---@class H3UI.FocusEntry
---@field chain H3UI.FocusStep[] The containers that hold the control, from the root down.
---@field layout openmw.ui.Layout
---@field record H3UI.FocusRecord

---@alias H3UI.FocusIntent 'up'|'down'|'left'|'right'|'activate'|'cancel'|'use'|'remove'

---@class H3UI.FocusManager
---@field close fun(surface: H3UI.FocusSurface)
---@field deliver fun(intent: H3UI.FocusIntent): boolean
---@field flush fun()
---@field isOpen fun(surface: H3UI.FocusSurface): boolean
---@field open fun(surface: H3UI.FocusSurface)
---@field top fun(): H3UI.FocusSurface?
---@field focus fun(surface: H3UI.FocusSurface, layout?: openmw.ui.Layout): boolean
---@field focused fun(surface: H3UI.FocusSurface): openmw.ui.Layout?
---@field intent fun(surface: H3UI.FocusSurface, intent: H3UI.FocusIntent): boolean
---@field navigate fun(surface: H3UI.FocusSurface, direction: 'up'|'down'|'left'|'right'): boolean
---@field press fun(device: H3UI.InputBindingDevice, button: integer): boolean Offers a press to the surface on top. Returns whether it took it.
---@field refresh fun(surface: H3UI.FocusSurface)
---@field surface fun(root: (fun(): openmw.ui.Layout?), onCancel?: fun(), onIntent?: (fun(intent: 'use'|'remove'): boolean?), onPress?: (fun(device: H3UI.InputBindingDevice, button: integer): boolean?), onFocus?: fun(layout?: openmw.ui.Layout)): H3UI.FocusSurface
---@field touch fun()

---@class H3UI.FocusRowRequest
---@field container openmw.ui.Layout
---@field depth integer
---@field forward boolean
---@field index integer
---@field rows H3UI.FocusRows

---@class H3UI.FocusSurface
---@field held { layout?: openmw.ui.Layout } Weak, so a replaced layout is not kept alive.
---@field onCancel? fun(): nil
---@field onFocus? fun(layout?: openmw.ui.Layout)
---@field onIntent? fun(intent: 'use'|'remove'): boolean?
---@field onPress? fun(device: H3UI.InputBindingDevice, button: integer): boolean?
---@field path? (string|integer)[]
---@field root fun(): openmw.ui.Layout?
---@field row? { rows: H3UI.FocusRows, index: integer, depth: integer } The innermost scrolling row that leads to the focused control.

---@class H3UI.FocusSurfaceOptions
---@field onCancel? fun(): nil Runs when Cancel reaches the surface and the focused control did not use it.
---@field onFocus? fun(layout?: openmw.ui.Layout) Runs when another control gets focus, or none has it any more. A control that was built again counts as another.
---@field onIntent? fun(intent: 'use'|'remove'): boolean? Runs when Use or Remove reaches the surface and the focused control did not use it. Returns whether it did anything.
---@field onPress? fun(device: H3UI.InputBindingDevice, button: integer): boolean? Runs for every key and button pressed while the surface is on top, before the press becomes an intent. Returns true to keep it from becoming one.

---@class H3UI.Surface
---@field close fun() Stops receiving intents; the surface opened before this one receives them again.
---@field isOpen fun(): boolean
---@field isTop fun(): boolean Whether this surface is the one that receives intents.
---@field open fun() Brings the surface to the top, so it receives intents.
---@field refresh fun() Finds the focused control again after the layout was replaced by hand.
---@field focus fun(layout?: openmw.ui.Layout): boolean Puts focus on a control, or clears it with nil.
---@field focused fun(): openmw.ui.Layout? The control that holds focus.
---@field intent fun(intent: H3UI.FocusIntent): boolean Delivers one intent. Returns whether it did anything.

---@class H3UI.FocusRecord
---@field at? string Name of the child whose place the control takes when it holds other controls.
---@field component string
---@field container? boolean A row, column, list or grid that only asked for focus to wrap.
---@field invalidate? fun(): nil
---@field wrap boolean

---@class H3UI.FocusRows
---@field axis? 'horizontal'|'vertical' The direction the rows run in, when the body is not a row or column that says so itself.
---@field count fun(): integer Rows the collection has, built or not.
---@field ensure fun(index: integer): openmw.ui.LayoutOrElement? Scrolls to a row, building it, and returns it.
---@field first fun(): integer Index of the first row the body currently holds.

---@class H3UI.FocusStep
---@field container openmw.ui.Layout
---@field index integer Position among the container's children; the item index in a list that builds rows on demand.
---@field key string|integer The child's name, or its index when it has none.
---@field rows? H3UI.FocusRows

---@class H3UI.ComponentOptions
---@field disabled? boolean Leaves the control out of focus order.
---@field focusable? boolean False leaves the control out of focus order.
---@field focusWrap? boolean On a row, column, list or grid: focus wraps from one end to the other.
---@field class? string
---@field classes? string|string[]|table<string, boolean>
---@field role? string
---@field style? H3UI.Style|H3UI.StyleMap
---@field tone? string
---@field variant? string

---@class H3UI.ComponentRecord
---@field classes table<string, boolean>
---@field component string
---@field recipe? string
---@field role? string
---@field selected? boolean
---@field source table
---@field style? H3UI.Style|H3UI.StyleMap
---@field tone? string
---@field variant? string

---@class H3UI.ComponentSlot
---@field external? string
---@field props? string
---@field retained? boolean
---@field template? string

---@class H3UI.ConfirmDialogOptions: H3UI.DialogOptions
---@field actionGap? number
---@field actions? (string|H3UI.DialogAction)[]
---@field cancelLabel? string
---@field confirmLabel? string
---@field confirmTone? string
---@field onCancel? fun(action: H3UI.DialogAction, layout: openmw.ui.Layout): boolean?
---@field onConfirm? fun(action: H3UI.DialogAction, layout: openmw.ui.Layout): boolean?

---@class H3UI.ConstructorSurface
---@field bookFrame fun(options?: H3UI.BookFrameOptions): openmw.ui.Layout
---@field box fun(options?: H3UI.BoxOptions): openmw.ui.Layout
---@field button fun(options?: H3UI.ButtonOptions): openmw.ui.Layout
---@field collapsible fun(options?: H3UI.CollapsibleOptions): openmw.ui.Layout
---@field column fun(options?: H3UI.ColumnOptions): openmw.ui.Layout
---@field component fun(name: string, spec?: table): openmw.ui.Layout
---@field confirmDialog fun(spec?: H3UI.ConfirmDialogOptions): openmw.ui.Layout
---@field dialog fun(spec?: H3UI.DialogOptions): openmw.ui.Layout
---@field divider fun(options?: H3UI.DividerOptions): openmw.ui.Layout
---@field grid fun(options?: H3UI.GridOptions): openmw.ui.Layout
---@field iconButton fun(options?: H3UI.IconButtonOptions): openmw.ui.Layout
---@field image fun(options?: H3UI.ImageOptions): openmw.ui.Layout
---@field itemGrid fun(spec?: H3UI.ItemGridOptions): openmw.ui.Layout
---@field itemSlot fun(options?: H3UI.ItemSlotOptions): openmw.ui.Layout
---@field list fun(options?: H3UI.ListOptions): openmw.ui.Layout
---@field listItem fun(options?: H3UI.ListItemOptions): openmw.ui.Layout
---@field meter fun(options?: H3UI.MeterOptions): openmw.ui.Layout
---@field numberInput fun(options?: H3UI.NumberInputOptions): openmw.ui.Layout
---@field recipe fun(name: string, spec?: table): openmw.ui.Layout
---@field row fun(options?: H3UI.RowOptions): openmw.ui.Layout
---@field searchableList fun(spec?: H3UI.SearchableListOptions): openmw.ui.Layout
---@field searchInput fun(options?: H3UI.SearchInputOptions): openmw.ui.Layout
---@field section fun(spec?: H3UI.SectionOptions): openmw.ui.Layout
---@field scroll fun(options: H3UI.ScrollOptions): openmw.ui.Layout
---@field selector fun(options?: H3UI.SelectorOptions): openmw.ui.Layout
---@field settings fun(spec?: H3UI.SettingsOptions): openmw.ui.Layout
---@field settingsPage fun(spec: H3UI.SettingsPageOptions): openmw.ui.Layout
---@field slider fun(options?: H3UI.SliderOptions): openmw.ui.Layout
---@field spacer fun(options?: H3UI.SpacerOptions|number, height?: number): openmw.ui.Layout
---@field tabbedWindow fun(spec?: H3UI.TabbedWindowOptions): openmw.ui.Layout
---@field tabs fun(options?: H3UI.TabsOptions): openmw.ui.Layout
---@field text fun(options?: H3UI.TextOptions|string|number): openmw.ui.Layout
---@field textInput fun(options?: H3UI.TextInputOptions): openmw.ui.Layout
---@field toggle fun(options?: H3UI.ToggleOptions): openmw.ui.Layout
---@field token fun(path: string): H3UI.TokenReference
---@field tooltip fun(options?: H3UI.TooltipOptions): openmw.ui.Layout
---@field window fun(options?: H3UI.WindowOptions): openmw.ui.Layout

---@class H3UI.DialogAction
---@field class? string
---@field classes? string[]|table<string, boolean>
---@field component? string
---@field events? table
---@field external? table
---@field label? string
---@field labelProps? table
---@field name? string
---@field onActivate? fun(action: H3UI.DialogAction, layout: openmw.ui.Layout): boolean?
---@field props? table
---@field role? string
---@field style? table
---@field template? openmw.ui.Template
---@field tone? string
---@field userData? H3.UserData
---@field variant? string

---@class H3UI.DialogOptions
---@field body? H3UI.DialogBody
---@field children? openmw.ui.Layout|openmw.ui.Layout[]
---@field class? string
---@field classes? string[]|table<string, boolean>
---@field content? openmw.ui.Layout|openmw.ui.Layout[]
---@field events? table
---@field external? table
---@field name? string
---@field props? table
---@field style? table
---@field template? openmw.ui.Template
---@field title? string
---@field titleProps? table
---@field tone? string
---@field userData? H3.UserData
---@field variant? string

---@class H3UI.DividerOptions: H3.DividerOptions, H3UI.ComponentOptions

---@class H3UI.Document
---@field h3ui integer Document format version.
---@field root H3UI.Spec Portable component or recipe spec.

---@class H3UI.Environment
---@field focus? H3UI.FocusManager
---@field publicComponents string[]
---@field recipes table<string, H3UI.Recipe>
---@field registry H3UI.Registry
---@field resolver H3UI.Resolver
---@field resolveTheme fun(): H3UI.Theme

---@class H3UI.ExplainResult
---@field document H3UI.Document
---@field layout openmw.ui.Layout
---@field nodes H3UI.TraceEntry[]
---@field theme string

---@class H3UI.GridOptions: H3.GridOptions, H3UI.ComponentOptions

---@class H3UI.IconButtonOptions: H3.IconButtonOptions, H3UI.ComponentOptions

---@class H3UI.ImageOptions: H3.ImageOptions, H3UI.ComponentOptions

---@class H3UI.InputActionDefinition
---@field bindings H3UI.InputBindingSlot[]
---@field info openmw.input.ActionInfo
---@field settingKey string

---@class H3UI.InputBindingStates
---@field Cleared 'cleared'
---@field Configured 'configured'
---@field Uninitialized 'uninitialized'

---@class H3UI.InputBindingRecord
---@field button integer
---@field device H3UI.InputBindingDevice
---@field key string
---@field type 'action'

---@class H3UI.InputBindingRecording
---@field argument H3UI.InputBindingRecordingArgument
---@field refresh fun(): nil
---@field slot H3UI.InputBindingSlot

---@class H3UI.InputBindingRecordingArgument
---@field bindings H3UI.InputBindingSlot[]
---@field key string
---@field type 'action'

---@class H3UI.InputBindingSlot
---@field default? integer
---@field device H3UI.InputBindingDevice
---@field id string
---@field label? string

---@class H3UI.Intent
---@field Activate 'H3UI.Activate'
---@field Cancel 'H3UI.Cancel'
---@field Down 'H3UI.NavigateDown'
---@field Left 'H3UI.NavigateLeft'
---@field Remove 'H3UI.Remove'
---@field Right 'H3UI.NavigateRight'
---@field Use 'H3UI.Use'
---@field Up 'H3UI.NavigateUp'

---@class H3UI.ItemGridOptions
---@field offset? number
---@field onScroll? fun(offset: number)
---@field overscan? integer
---@field rowHeight? number Height of a slot row; required with `scroll`.
---@field scroll? boolean Put the grid in a scroll container. Requires `props.size`.
---@field step? number
---@field windowed? boolean With `scroll`, build only the slot rows in view.
---@field class? string
---@field classes? string[]|table<string, boolean>
---@field columnGap? number
---@field columns? integer
---@field events? table
---@field external? table
---@field items? H3UI.ItemGridItem[]
---@field name? string
---@field onActivate? fun(item: H3UI.ItemGridItem, index: integer, layout: openmw.ui.Layout): boolean?
---@field onLayout? fun(item: H3UI.ItemGridItem, index: integer, layout: openmw.ui.Layout): nil Construction hook
---receiving each produced layout. Fixtures use it to register identity maps for retained
---selection without a second structure walk.
---@field props? table
---@field rowGap? number
---@field rowProps? table
---@field style? table
---@field template? openmw.ui.Template
---@field tone? string
---@field userData? H3.UserData
---@field variant? string

---@class H3UI.ItemSlotOptions: H3.ItemSlotOptions, H3UI.ComponentOptions

---@class H3UI.LayoutConditions
---@field screen number[] The size the windows were laid out on, in the interface's own pixels.
---@field textSize { header: number, normal: number }
---@field transparency { chrome: number, menu: number }

---@class H3UI.LayoutDocument
---@field conditions H3UI.LayoutConditions
---@field h3ui_layout integer Format version.
---@field root H3UI.LayoutNode
---@field textures H3UI.LayoutTexture[]
---@field theme string

---@class H3UI.LayoutNode
---@field content? H3UI.LayoutNode[]
---@field element? boolean True for the root of a nested Element.
---@field external? table<string, any>
---@field interactive? string[] The events it listens for, sorted.
---@field layer? string Only on the root.
---@field name? string
---@field props? table<string, any>
---@field template? H3UI.LayoutNode[]
---@field type string

---@class H3UI.LayoutTexture
---@field offset number[]
---@field path string
---@field size number[]

---@alias H3UI.LayoutValueKind 'alignment'|'boolean'|'color'|'number'|'string'|'texture'|'vector2'|'vector4'

---@class H3UI.ListItemOptions: H3.ListItemOptions, H3UI.ComponentOptions

---@class H3UI.ListOptions: H3.ListOptions, H3UI.ComponentOptions

---@class H3UI.MeterOptions: H3.MeterOptions, H3UI.ComponentOptions

---@class H3UI.NineSliceOptions
---@field alpha? number
---@field backgroundProps? table
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field contentProps? table
---@field events? table
---@field external? table
---@field inset? number Fixed inset for content inside the nine-slice frame.
---@field name? string
---@field props? table
---@field source H3UI.ChromeFrame
---@field tint? openmw.util.Color
---@field userData? H3.UserData

---@class H3UI.NumberInputOptions: H3.NumberInputOptions, H3UI.ComponentOptions

---@class H3UI.ParityAlignFlags
---@field bottom boolean
---@field left boolean
---@field right boolean
---@field top boolean

---@class H3UI.ParityCaptureOptions
---@field layouts? string[] Only these layouts, in manifest order; every layout when absent.
---@field settleSeconds? number Real seconds between a change to the screen and its capture.
---@field shotSeconds? number Real seconds the engine is left to write each capture.

---@class H3UI.ParityLive What a reconstruction built live does that a captured one does not.
---@field invalidate? fun() Redraws the window once it has been moved.
---@field onDrop fun(source: H3UI.DragSlot, target: H3UI.DragSlot) Called on the slot an item is dropped in.

---@class H3UI.ParityManifestEntry
---@field group 'main'|'dialogue'|'services'|'chargen'|'system'|'overlays'
---@field layout string
---@field object? openmw.LObject The container or actor a window is about, when the caller has chosen one.
---@field masks string[]
---@field opens H3UI.ParityOpens
---@field state string
---@field status 'not started'|'fixture'|'diffed'|'exact'

---@class H3UI.ParityOpens
---@field closes? string How a dialog is closed by hand; the fixture skips a dialog without it.
---@field inMode? string The mode the window opens from; the fixture skips a manual entry without it. For a target entry, the mode whose windows the engine shows beside it.
---@field kind 'mode'|'dialog'|'message'|'interactiveMessage'|'hud'|'manual'|'target'
---@field mode? string
---@field steps? string The click that opens a manual entry's window.
---@field target? string The record of the container or actor a target entry's window is about.
---@field text? string
---@field windows? string[]

---@class H3UI.ParityReconstructionContext
---@field growth openmw.util.Vector2 How much larger than declared the reconstruction's root is.
---@field fills? table<string, fun(props: table, external?: table): openmw.ui.Layout> What stands for a widget the engine fills in from C++, by name.
---@field hidden? table<string, boolean> Widgets the engine hides at run time, by name.
---@field sliderRange? integer
---@field sliderValue? integer
---@field texts table<string, string> Text the engine sets at run time, by widget name; tags are resolved.

---@class H3UI.PendingTheme
---@field expectedTheme string
---@field id string

---@class H3UI.RecipeContext: H3UI.ConstructorSurface, H3UI.ResolveContext
---@field _isChildScope boolean Whether this context belongs to a disposable child scope.
---@field child fun(options?: H3UI.ScopeOptions): H3UI.RecipeContext Create a child recipe context with a separate invalidation target.
---@field patch? fun(layout: openmw.ui.Layout, styles: table<string, H3UI.Style>)
---@field isolate fun(build: fun(inner: H3UI.RecipeContext): openmw.ui.Layout): openmw.ui.Element, H3UI.RecipeContext
---@field recipe string
---@field scroller fun(layout: openmw.ui.Layout): H3.CollectionScroller
---@field setChildren fun(layout: openmw.ui.Layout, children: openmw.ui.LayoutOrElement[])
---@field setSelected? fun(layout: openmw.ui.Layout, selected: boolean)

---@class H3UI.Registry
---@field contentTarget fun(layout: openmw.ui.Layout): openmw.ui.Layout
---@field controller fun(layout: openmw.ui.Layout): table?
---@field focusable fun(layout: openmw.ui.Layout): H3UI.FocusRecord?
---@field setFocused fun(layout: openmw.ui.Layout, focused: boolean): boolean
---@field rows fun(layout: openmw.ui.Layout): openmw.ui.Layout?, H3UI.FocusRows?
---@field wrapsFocus fun(layout: openmw.ui.Layout): boolean
---@field build fun(name: string, args: table, themeStyles: table, inlineStyles: table, stateStyles: table?, invalidate: fun()?, selectionStyles: table?, selected: boolean?): openmw.ui.Layout
---@field get fun(name: string): H3UI.ComponentAdapter
---@field has fun(name: string): boolean
---@field patch fun(layout: openmw.ui.Layout, styles: table)
---@field publicComponents fun(): string[]
---@field setSelected fun(layout: openmw.ui.Layout, selected: boolean): boolean
---@field slots fun(name: string): string[]
---@field supportsRuntimeState fun(name: string): boolean
---@field supportsSelection fun(name: string): boolean
---@field validateSlot fun(name: string, slot: string): boolean

---@class H3UI.ResolveContext
---@field invalidate? fun(): nil
---@field recipe? string
---@field theme H3UI.Theme

---@class H3UI.Resolver
---@field build fun(scope: H3UI.Scope, input: H3UI.Spec|H3UI.Document, trace?: H3UI.TraceEntry[]): openmw.ui.Layout
---@field component fun(scope: H3UI.Scope, name: string, input?: table, trace?: H3UI.TraceEntry[]): openmw.ui.Layout
---@field explain fun(scope: H3UI.Scope, input: H3UI.Spec|H3UI.Document): H3UI.ExplainResult
---@field recipe fun(scope: H3UI.Scope, name: string, input?: table, trace?: H3UI.TraceEntry[]): openmw.ui.Layout

---@class H3UI.RowOptions: H3.RowOptions, H3UI.ComponentOptions
---@field gap? number|H3UI.TokenReference

---@class H3UI.RuntimeState
---@field ["protected"]? H3UI.StyleProtection
---@field active H3UI.SelectionDeltaList
---@field adapter H3UI.ComponentAdapter
---@field baseState? string
---@field compiled H3UI.CompiledRuntimeStyles
---@field currentState? string
---@field focused? boolean The pointer rests on the control.
---@field navFocused? boolean Focus navigation is on the control.
---@field focusGain? H3UI.RuntimeEventHandler
---@field focusLoss? H3UI.RuntimeEventHandler
---@field invalidate? fun(): nil
---@field mousePress? H3UI.RuntimeEventHandler
---@field mouseRelease? H3UI.RuntimeEventHandler
---@field pressed? boolean
---@field targets table<H3UI.StyleTargetMarker, table>

---@class H3UI.RuntimeStyleSet
---@field baseState? string
---@field hover? H3UI.StyleMap
---@field pressed? H3UI.StyleMap

---@class H3UI.RuntimeTypeDescriptor
---@field name string

---@class H3UI.Scope: H3UI.ConstructorSurface
---@field _isChildScope boolean Whether this scope is a disposable child of another scope.
---@field child fun(options?: H3UI.ScopeOptions): H3UI.Scope Create a child scope sharing theme, recipes, and tokens with separate invalidation.
---@field destroy fun() Destroy Elements created and owned by this scope and its children.
---@field explain fun(spec: H3UI.Spec|H3UI.Document): table
---@field focusOrder fun(root?: openmw.ui.Layout): openmw.ui.Layout[] The controls that can take focus, in the order focus visits them.
---@field invalidate? fun(): nil
---@field isolate fun(build: fun(inner: H3UI.Scope): openmw.ui.Layout): openmw.ui.Element, H3UI.Scope Build a subtree in a nested Element owned by a new child scope. Requires a child scope.
---@field patch fun(layout: openmw.ui.Layout, styles: table<string, H3UI.Style>) Patch retained semantic slot targets and invalidate this scope.
---@field recipes table<string, H3UI.Recipe>
---@field resolve fun(spec: H3UI.Spec|H3UI.Document): openmw.ui.Layout
---@field resolveTheme fun(): H3UI.Theme
---@field scroller fun(layout: openmw.ui.Layout): H3.CollectionScroller The handle for reading and moving a mounted scroll container; a scrolling list or grid adds the row functions.
---@field surface fun(options?: H3UI.FocusSurfaceOptions): H3UI.Surface A handle on this scope's mounted Element as a surface focus can move on.
---@field setChildren fun(layout: openmw.ui.Layout, children: openmw.ui.LayoutOrElement[]) Replace a mounted layout's content with fresh children and invalidate the owning scope.
---@field setSelected fun(layout: openmw.ui.Layout, selected: boolean) Change retained selection state and invalidate this scope.
---@field spec fun(): H3UI.SpecScope Returns the same constructor vocabulary backed by portable specs instead of OpenMW layouts.

---@class H3UI.ScopeOptions
---@field _ownsElement? boolean Internal ownership flag used by child scopes.
---@field element? fun(): openmw.ui.Element? Returns the mounted Element targeted by this scope's invalidation. Caller-owned unless explicitly internal to a child update domain.
---@field invalidate? fun(): nil Called when H3UI-owned interaction or recipe state needs a mounted Element update.
---@field recipes? table<string, H3UI.Recipe>

---@class H3UI.ScreenPositionArgument
---@field l10n? string
---@field name? string
---@field title? string

---@class H3UI.ScreenPositionPopup
---@field alive boolean
---@field element? openmw.ui.Element
---@field generation integer

---@class H3UI.SearchableListOptions
---@field itemHeight? number|fun(index: integer): number Height of a result row, or with `windowed` the height of each item; required with `scroll`.
---@field offset? number With `scroll`, the scroll offset to start at, in pixels.
---@field onScroll? fun(offset: number)
---@field overscan? integer
---@field scroll? boolean Put the results in a scroll container. Requires `listProps.size`.
---@field step? number
---@field windowed? boolean With `scroll`, build only the result rows in view.
---@field class? string
---@field classes? string[]|table<string, boolean>
---@field clearable? boolean
---@field clearLabel? string
---@field events? table
---@field external? table
---@field gap? number
---@field inputProps? table
---@field items? H3UI.SearchableListItem[]
---@field listProps? table
---@field listStyle? table
---@field name? string
---@field onActivate? fun(item: H3UI.SearchableListItem, index: integer, layout: openmw.ui.Layout): boolean?
---@field onQueryChange? fun(value: string, layout: openmw.ui.Layout): nil
---@field props? table
---@field query? string
---@field searchProps? table
---@field searchStyle? table
---@field style? table
---@field template? openmw.ui.Template
---@field text? fun(item: H3UI.SearchableListItem, index: integer): string Text used for construction-time matching.
---@field tone? string
---@field userData? H3.UserData
---@field variant? string

---@class H3UI.SearchInputOptions: H3.SearchInputOptions, H3UI.ComponentOptions

---@class H3UI.SectionOptions
---@field bodyExternal? table
---@field bodyProps? table
---@field children? openmw.ui.Layout|openmw.ui.Layout[]
---@field class? string
---@field classes? string[]|table<string, boolean>
---@field content? openmw.ui.Layout|openmw.ui.Layout[]
---@field dividerProps? table
---@field events? table
---@field external? table
---@field gap? number
---@field headerGap? number
---@field name? string
---@field props? table
---@field secondary? string|number
---@field secondaryProps? table
---@field style? table
---@field template? openmw.ui.Template
---@field title? string
---@field titleProps? table
---@field tone? string
---@field userData? H3.UserData
---@field variant? string

---@class H3UI.SelectionState
---@field deltas table<string, H3UI.SelectionDeltaList>
---@field runtime? H3UI.RuntimeState
---@field runtimeCompiled? table<string, H3UI.CompiledRuntimeStyles>
---@field runtimeCounts? table<string, integer>
---@field selected boolean

---@class H3UI.SelectionStyles
---@field base H3UI.StyleMap
---@field baseRuntime? H3UI.RuntimeStyleSet
---@field selected H3UI.StyleMap
---@field selectedRuntime? H3UI.RuntimeStyleSet

---@class H3UI.SelectorOptions: H3.SelectorOptions, H3UI.ComponentOptions

---@class H3UI.SerializableUserdata: H3.EngineUserdata
---@field a? number
---@field b? number
---@field g? number
---@field r? number
---@field w? number
---@field x? number
---@field y? number
---@field z? number

---@class H3UI.SettingsLimitSource A limit taken from another number field of the same group.
---@field key string The field whose value is the limit.
---@field offset? number Added to that value. Defaults to 0.

---@alias H3UI.SettingsFieldKind 'toggle'|'slider'|'numberInput'|'selector'|'textInput'|'header'|'custom'|'engine'

---@class H3UI.SettingsFieldOptions One stored setting, as a mod describes it.
---@field key? string The key the value is stored under in the group's section. Only a `header` has none.
---@field kind H3UI.SettingsFieldKind
---@field name string Localisation key of the field's name.
---@field description? string Localisation key of a sentence about the field.
---@field default? any The value until another is stored. Only a `custom` field that stores nothing, and a `header`, have none.
---@field build? fun(control: H3UI.SettingsControl): openmw.ui.Layout Draws a `custom` field's control.
---@field width? number The room a `custom` control takes beside the name.
---@field height? number The height of a `custom` control. Defaults to one line.
---@field get? fun(stored: any): any What a `custom` field shows for a stored value; nil shows the default.
---@field set? fun(value: any, store: fun(value: any)) Writes a `custom` field's new value. Defaults to storing it.
---@field reset? fun() Puts a `custom` field back. Defaults to writing its default.
---@field isDefault? fun(): boolean Whether a `custom` field has nothing to put back. Defaults to whether it shows its default.
---@field dependsOn? string[] Fields of the group a `custom` field is drawn again after.
---@field renderer? string The engine renderer of a `custom` or `engine` field.
---@field argument? table The argument that renderer takes.
---@field min? number Lowest value of a number field. A slider needs it.
---@field max? number Highest value of a number field. A slider needs it.
---@field step? number How far one press moves a number. Defaults to a twentieth of its range, or to one.
---@field integer? boolean Whether a number field holds whole numbers only.
---@field options? string[] What a selector offers: localisation keys, stored as written.
---@field enabledBy? string A field of the group that decides whether this one can be changed.
---@field enabledWhen? boolean|number|string The value that field must have. Defaults to true, for a toggle.
---@field minFrom? H3UI.SettingsLimitSource A lower limit that follows another field.
---@field maxFrom? H3UI.SettingsLimitSource An upper limit that follows another field.

---@class H3UI.SettingsGroupOptions One storage section of settings, as a mod describes it.
---@field key string The storage section. The engine expects it to begin with `Settings`.
---@field scope? 'player' Where the section is stored. Only `player` is supported.
---@field l10n string The localisation context of every name and description.
---@field name string Localisation key of the group's name.
---@field description? string
---@field permanentStorage? boolean Whether values outlive a save. Defaults to true.
---@field reset? fun() Puts the whole group back. Defaults to putting each field back.
---@field fields H3UI.SettingsFieldOptions[]

---@class H3UI.SettingsControl What a `custom` field draws its control from.
---@field ui H3UI.RecipeContext
---@field value any The value to show.
---@field enabled boolean Whether the field can be changed now.
---@field width number
---@field height number
---@field events? table Events every control of the page takes as well as its own.
---@field set fun(value: any) Stores a new value.
---@field redraw fun() Draws the field again, for one that shows more than its stored value.

---@class H3UI.SettingsFieldDescription: H3UI.SettingsFieldOptions A checked field.
---@field min number
---@field max number
---@field integer boolean

---@class H3UI.SettingsGroupDescription A checked group, as `describeSettings` returns it.
---@field key string
---@field scope 'player'
---@field l10n string
---@field name string
---@field description? string
---@field permanentStorage boolean
---@field reset? fun()
---@field fields H3UI.SettingsFieldDescription[]
---@field byKey table<string, H3UI.SettingsFieldDescription>
---@field dependents table<string, string[]> The fields to draw again when the keyed field changes.

---@class H3UI.SettingsPageRegistration A mod's settings, registered as one H3UI page.
---@field key string The page's key: the engine page its groups belong to.
---@field l10n string The localisation context of the page's name and description.
---@field name string Localisation key of the page's name.
---@field description? string
---@field searchHints? string Words the options window's search finds the page by.
---@field groups (H3UI.SettingsGroupOptions|H3UI.SettingsGroupDescription)[]
---@field size? openmw.util.Vector2 The page's size in pixels. Defaults to the room the options window has as it first opens.
---@field minWidth? number The narrowest the page may be without a `size`. The options window scrolls sideways where it has less room.
---@field enginePage? boolean|string Whether the engine also draws a page of its own for the groups, and the localisation key of its name if that differs. Defaults to false.

---@class H3UI.RegisteredSettingsPage
---@field key string
---@field name string
---@field searchHints? string
---@field groups H3UI.SettingsGroupDescription[]
---@field size? openmw.util.Vector2
---@field minWidth? number
---@field events table
---@field offset? number How far down the page is scrolled.
---@field follow fun(layout?: openmw.ui.Layout) Explains the control that has focus.
---@field ui H3UI.Scope
---@field element openmw.ui.Element
---@field options openmw.ui.SettingsPageOptions
---@field surface H3UI.Surface

---@class H3UI.SettingsPageOptions
---@field events? table Events of the page's own frame.
---@field controlEvents? table Events every control of the page takes as well as its own.
---@field groups (H3UI.SettingsGroupOptions|H3UI.SettingsGroupDescription)[] The groups the page shows, in order.
---@field size? openmw.util.Vector2 The page's size in pixels. Defaults to 900 by 640.
---@field offset? number How far down the page starts, in pixels.
---@field onScroll? fun(offset: number)
---@field followFocus? fun(follow: fun(layout?: openmw.ui.Layout)) Is given what to call when another control gets focus, which a surface's `onFocus` says, so the page explains that control.
---@field name? string
---@field external? table

---@class H3UI.SettingsPageRow A heading or a field of a settings page, and where it is drawn.
---@field group H3UI.SettingsGroupDescription
---@field field? H3UI.SettingsFieldDescription Absent for a group's heading.
---@field controlHeight? number The height of the field's control.
---@field top number
---@field height number
---@field explanation string What the bottom of the page says about the row.
---@field resetRoom? openmw.ui.Layout Holds the button that puts the field back.
---@field resets? boolean Whether that button is there.
---@field nameWidth? number The width a field's name may take before it wraps.
---@field nameLines? integer The lines the name is reckoned to take.
---@field index? integer The row's place among the page's rows.
---@field layout? openmw.ui.Layout
---@field shown? boolean|number|string The value the row's control was last drawn with.
---@field settled? boolean Whether a notice about the field has been heard yet.
---@field heard? any The stored value at the last notice about the field.

---@class H3UI.SettingsPageState What a settings page does when one of its sections changes, and what it explains.
---@field explain fun()
---@field focused? H3UI.SettingsPageRow The row of the control that has focus.
---@field pointed? H3UI.SettingsPageRow The row the pointer is on.
---@field changed fun(groupKey: string, key?: string)
---@field shown fun(groupKey: string, key: string, value: any)

---@class H3UI.SettingsCustomField: H3UI.SettingsFieldBase A field the caller has drawn already.
---@field kind 'custom'
---@field layout openmw.ui.Layout

---@class H3UI.SettingsFieldBase
---@field actions? openmw.ui.Layout[] Layouts placed after the control, such as a reset button.
---@field description? string A sentence shown on a line of its own under the field.
---@field descriptionProps? table Properties of that sentence.
---@field labelExternal? table External properties of the label, or of the label and description together.
---@field class? string
---@field classes? string[]|table<string, boolean>
---@field gap? number
---@field label? string
---@field labelClass? string
---@field labelClasses? string[]|table<string, boolean>
---@field labelProps? table
---@field labelStyle? table
---@field role? string
---@field rowClass? string
---@field rowClasses? string[]|table<string, boolean>
---@field rowExternal? table
---@field rowName? string
---@field rowProps? table
---@field rowRole? string
---@field rowStyle? table
---@field style? table
---@field tone? string
---@field variant? string

---@class H3UI.SettingsNumberInputField: H3UI.SettingsFieldBase
---@field integer? boolean
---@field kind 'numberInput'
---@field max? number
---@field min? number
---@field onChange? fun(value: number, layout: openmw.ui.Layout): boolean?
---@field onCommit? fun(value: number, layout: openmw.ui.Layout): boolean?
---@field step? number
---@field value? number

---@class H3UI.SettingsOptions
---@field children? openmw.ui.Layout[]
---@field class? string
---@field classes? string[]|table<string, boolean>
---@field events? table
---@field external? table
---@field fieldGap? number
---@field fields? H3UI.SettingsField[]
---@field gap? number
---@field name? string
---@field props? table
---@field style? table
---@field template? openmw.ui.Template
---@field title? string
---@field titleStyle? table
---@field tone? string
---@field userData? H3.UserData
---@field variant? string

---@class H3UI.SettingsSelectorField: H3UI.SettingsFieldBase
---@field buttonProps? table
---@field emptyLabel? string
---@field iconProps? table
---@field items? (string|H3.SelectorItem)[]
---@field kind 'selector'
---@field labelProps? table
---@field labelTemplate? openmw.ui.Template
---@field onSelect? fun(index: integer, item: string|H3.SelectorItem): nil
---@field selected? integer

---@class H3UI.SettingsSliderField: H3UI.SettingsFieldBase
---@field emptyProps? table
---@field fillProps? table
---@field kind 'slider'
---@field max? number
---@field min? number
---@field onChange? fun(value: number, layout: openmw.ui.Layout): boolean?
---@field step? number
---@field value? number

---@class H3UI.SettingsTextInputField: H3UI.SettingsFieldBase
---@field kind 'textInput'
---@field onChange? fun(value: string, layout: openmw.ui.Layout): boolean?
---@field text? string

---@class H3UI.SettingsToggleField: H3UI.SettingsFieldBase
---@field kind 'toggle'
---@field offLabel? string
---@field onChange? fun(value: boolean, layout: openmw.ui.Layout): boolean?
---@field onLabel? string
---@field value? boolean

---@class H3UI.ScrollOptions: H3.ScrollOptions, H3UI.ComponentOptions

---@class H3UI.SliderOptions: H3.SliderOptions, H3UI.ComponentOptions

---@class H3UI.SpacerOptions: H3.SpacerOptions, H3UI.ComponentOptions

---@class H3UI.SpecScope
---@field bookFrame fun(options?: H3UI.BookFrameOptions): H3UI.Spec
---@field box fun(options?: H3UI.BoxOptions): H3UI.Spec
---@field button fun(options?: H3UI.ButtonOptions): H3UI.Spec
---@field collapsible fun(options?: H3UI.CollapsibleOptions): H3UI.Spec
---@field column fun(options?: H3UI.ColumnOptions): H3UI.Spec
---@field component fun(name: string, spec?: table): H3UI.Spec
---@field confirmDialog fun(spec?: H3UI.ConfirmDialogOptions): H3UI.Spec
---@field dialog fun(spec?: H3UI.DialogOptions): H3UI.Spec
---@field divider fun(options?: H3UI.DividerOptions): H3UI.Spec
---@field grid fun(options?: H3UI.GridOptions): H3UI.Spec
---@field iconButton fun(options?: H3UI.IconButtonOptions): H3UI.Spec
---@field image fun(options?: H3UI.ImageOptions): H3UI.Spec
---@field itemGrid fun(spec?: H3UI.ItemGridOptions): H3UI.Spec
---@field itemSlot fun(options?: H3UI.ItemSlotOptions): H3UI.Spec
---@field list fun(options?: H3UI.ListOptions): H3UI.Spec
---@field listItem fun(options?: H3UI.ListItemOptions): H3UI.Spec
---@field meter fun(options?: H3UI.MeterOptions): H3UI.Spec
---@field numberInput fun(options?: H3UI.NumberInputOptions): H3UI.Spec
---@field recipe fun(name: string, spec?: table): H3UI.Spec
---@field row fun(options?: H3UI.RowOptions): H3UI.Spec
---@field searchableList fun(spec?: H3UI.SearchableListOptions): H3UI.Spec
---@field searchInput fun(options?: H3UI.SearchInputOptions): H3UI.Spec
---@field section fun(spec?: H3UI.SectionOptions): H3UI.Spec
---@field scroll fun(options: H3UI.ScrollOptions): H3UI.Spec
---@field selector fun(options?: H3UI.SelectorOptions): H3UI.Spec
---@field settings fun(spec?: H3UI.SettingsOptions): H3UI.Spec
---@field settingsPage fun(spec: H3UI.SettingsPageOptions): H3UI.Spec
---@field slider fun(options?: H3UI.SliderOptions): H3UI.Spec
---@field spacer fun(options?: H3UI.SpacerOptions|number, height?: number): H3UI.Spec
---@field tabbedWindow fun(spec?: H3UI.TabbedWindowOptions): H3UI.Spec
---@field tabs fun(options?: H3UI.TabsOptions): H3UI.Spec
---@field text fun(options?: H3UI.TextOptions|string|number): H3UI.Spec
---@field textInput fun(options?: H3UI.TextInputOptions): H3UI.Spec
---@field toggle fun(options?: H3UI.ToggleOptions): H3UI.Spec
---@field token fun(path: string): H3UI.TokenReference
---@field tooltip fun(options?: H3UI.TooltipOptions): H3UI.Spec
---@field window fun(options?: H3UI.WindowOptions): H3UI.Spec

---@class H3UI.StringSelectorItem
---@field label string
---@field value string

---@class H3UI.Style
---@field external? table
---@field props? table
---@field template? openmw.ui.Template

---@class H3UI.StylePlan
---@field dynamicStyles? H3UI.RuntimeStyleSet
---@field themeStyles H3UI.StyleMap

---@class H3UI.StyleProtection
---@field [string] table<string, true|table<string, boolean>>

---@class H3UI.StyleTargetMarker
---@field kind 'external'|'props'
---@field option string
---@field slot string

---@class H3UI.SurfaceOptions
---@field alpha? number
---@field backgroundProps? table
---@field content? openmw.ui.Content|openmw.ui.LayoutOrElement[]
---@field events? table
---@field external? table
---@field name? string
---@field padding? number Empty space between the frame and the content on all four sides.
---@field props? table Fixed `size` or `relativeSize` makes a fixed surface; omit both for auto sizing.
---@field selected? H3UI.SurfaceSelectedOptions State chrome layer sharing the wrapper
---geometry and rendered after the normal border. Its visibility is the retained
---`selectedChrome` semantic target.
---@field skin table Chrome frame skin. Must define a positive `thickness`.
---@field tint? openmw.util.Color
---@field userData? H3.UserData

---@class H3UI.SurfaceSelectedOptions
---@field alpha? number Defaults to the surface alpha.
---@field backgroundProps? table
---@field props? table Retained control props for the selected chrome layer. Surface copies
---the table, defaults `visible` to false, `relativeSize` to full size, and
---`ignorePointerEvents` to true, then retains the copy as the layer props.
---@field skin? table Alternate chrome skin for the selected layer. Defaults to the surface skin.
---@field tint? openmw.util.Color

---@class H3UI.TabbedWindowOptions: H3UI.WindowOptions
---@field bodyExternal? table
---@field bodyProps? table
---@field bodyStyle? table
---@field gap? number
---@field items? (string|H3UI.TabbedWindowTab)[]
---@field onSelect? fun(index: integer, item: string|H3UI.TabbedWindowTab): nil
---@field selected? integer
---@field tabProps? table
---@field tabs? (string|H3UI.TabbedWindowTab)[]
---@field tabsStyle? table

---@class H3UI.TabbedWindowTab
---@field children? openmw.ui.Layout|openmw.ui.Layout[]
---@field content? openmw.ui.Layout|openmw.ui.Layout[]
---@field label string

---@class H3UI.TabsOptions: H3.TabsOptions, H3UI.ComponentOptions

---@class H3UI.TextInputOptions: H3.TextInputOptions, H3UI.ComponentOptions

---@class H3UI.TextOptions: H3.TextOptions, H3UI.ComponentOptions

---@class H3UI.TextureRegion
---@field offset openmw.util.Vector2
---@field path string
---@field size openmw.util.Vector2

---@class H3UI.Theme
---@field _index H3UI.ThemeRuleIndex
---@field _rawChrome H3UI.ChromeSpec
---@field _rawRules H3UI.ThemeRule[]
---@field _rawTokens table<string, H3UI.TokenDefinition>
---@field _rules H3UI.CompiledThemeRule[]
---@field _tokens table<string, H3UI.TokenValue>
---@field chrome fun(): H3UI.ChromeSpec
---@field findToken fun(path: string): H3UI.TokenValue?, boolean
---@field hasChrome fun(): boolean
---@field id integer
---@field name string
---@field parent? H3UI.Theme
---@field resolve fun(value: H3UI.TokenResolvable): H3UI.TokenValue
---@field token fun(path: string): H3UI.TokenValue

---@class H3UI.ThemeEntry
---@field author? string
---@field description? string
---@field hasChrome boolean
---@field id string
---@field name string
---@field theme H3UI.Theme

---@class H3UI.ThemeEntrySummary
---@field author? string
---@field description? string
---@field id string
---@field name string

---@class H3UI.ThemeRegistration: H3UI.ThemeSpec
---@field author? string
---@field description? string
---@field id string Stable namespaced identifier.
---@field name string Human-readable name shown in H3UI settings.

---@class H3UI.ThemeRule
---@field selector? H3UI.ThemeSelector
---@field source? string
---@field style H3UI.Style

---@class H3UI.ThemeRuleIndex
---@field component table<string, H3UI.CompiledThemeRule[]>
---@field generic H3UI.CompiledThemeRule[]
---@field state table<string, H3UI.ThemeRuleIndex>

---@class H3UI.ThemeSelector
---@field class? string
---@field component? string
---@field recipe? string
---@field role? string
---@field selected? boolean
---@field slot? string
---@field state? string
---@field tone? string
---@field variant? string

---@class H3UI.ThemeSpec
---@field author? string
---@field chrome? H3UI.ChromeSpec
---@field description? string
---@field extends? string
---@field name? string
---@field rules? H3UI.ThemeRule[]
---@field tokens? table<string, H3UI.TokenDefinition>

---@class H3UI.ToggleOptions: H3.ToggleOptions, H3UI.ComponentOptions

---@class H3UI.TokenReference
---@field path string

---@class H3UI.TooltipOptions: H3.TooltipOptions, H3UI.ComponentOptions

---@class H3UI.TraceEntry
---@field classes string[]
---@field component string
---@field inlineStyle H3UI.DocumentValue
---@field matched H3UI.TraceRule[]
---@field recipe? string
---@field role? string
---@field selected? boolean
---@field themeStyle H3UI.DocumentValue
---@field tone? string
---@field variant? string

---@class H3UI.TraceRule
---@field order integer
---@field selector H3UI.ThemeSelector
---@field slot string
---@field source? string
---@field specificity integer
---@field tier integer

---@class H3UI.UpdateRequest
---@field pending boolean
---@field resolveElement fun(): openmw.ui.Element?

---@class H3UI.VanillaBasisSkin
---@field align? string
---@field offset? integer[]
---@field states? H3UI.VanillaSkinState[]
---@field type string

---@class H3UI.VanillaLayout
---@field file string
---@field version? string
---@field widgets H3UI.VanillaWidget[]

---@class H3UI.VanillaMetrics
---@field layouts table<string, H3UI.VanillaLayout>
---@field skins table<string, H3UI.VanillaSkin>
---@field source H3UI.VanillaMetricsSource

---@class H3UI.VanillaMetricsSource
---@field build string
---@field commit string
---@field path string
---@field repository string

---@class H3UI.VanillaSkin
---@field align? string
---@field basis? H3UI.VanillaBasisSkin[]
---@field children? H3UI.VanillaSkinChild[]
---@field file string
---@field properties? H3UI.VanillaPair[]
---@field size? integer[]
---@field texture? string
---@field type string
---@field version? string
---@field widgets? H3UI.VanillaWidget[]

---@class H3UI.VanillaSkinChild
---@field align? string
---@field name? string
---@field offset? integer[]
---@field properties? H3UI.VanillaPair[]
---@field skin? string
---@field type string

---@class H3UI.VanillaSkinState
---@field colour? string
---@field name string
---@field offset? integer[]
---@field properties? H3UI.VanillaPair[]
---@field shift? string

---@class H3UI.VanillaWidget
---@field Align? string MyGUI reads `align`; this capitalised attribute is declared upstream and ignored.
---@field align? string
---@field layer? string
---@field name? string
---@field position? integer[]
---@field position_real? number[]
---@field properties? H3UI.VanillaPair[]
---@field skin? string
---@field type string
---@field userStrings? H3UI.VanillaPair[]
---@field widgets? H3UI.VanillaWidget[]

---@class H3UI.WindowOptions: H3.WindowOptions, H3UI.ComponentOptions

---@class openmw.interfaces
---@field H3ComponentTest? openmw.interfaces.H3ComponentTest
---@field H3UI? openmw.interfaces.H3UI
---@field H3UIParity? openmw.interfaces.H3UIParity

---@class openmw.interfaces.H3ComponentTest
---@field appearanceCoverage fun(invalidate?: fun()): openmw.ui.Layout
---@field applicationForm fun(invalidate?: fun(), rebuild?: fun(), state?: table): openmw.ui.Layout
---@field boundaries fun(): openmw.ui.Layout
---@field controlStates fun(): openmw.ui.Layout
---@field create fun(options?: H3ComponentTest.Options): openmw.ui.Element
---@field createDemo fun(name: H3ComponentTest.DemoName, options?: H3ComponentTest.Options): openmw.ui.Element
---@field exportDemo fun(name: H3ComponentTest.DemoName): string Shows a demo and returns it in the resolved layout format, as JSON.
---@field destroy fun(): boolean
---@field eventComposition fun(): openmw.ui.Layout
---@field inventoryPanel fun(invalidate?: fun(), rebuild?: fun(), state?: table): openmw.ui.Layout
---@field isOpen fun(): boolean
---@field magicMenu fun(invalidate?: fun(), rebuild?: fun(), state?: table): openmw.ui.Layout
---@field makeLayout fun(options?: H3ComponentTest.Options): openmw.ui.Layout
---@field refresh fun()
---@field relativeSizing fun(): openmw.ui.Layout
---@field toggle fun(options?: H3ComponentTest.Options): boolean
---@field windowGeometry fun(): openmw.ui.Layout

---@class openmw.interfaces.H3UI: H3UI

---@class openmw.interfaces.H3UIParity
---@field run fun(options?: H3UI.ParityCaptureOptions): nil
---@field stop fun(): nil
