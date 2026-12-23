---@omw-context menu|player

---Settings pages bound to storage: the `settings` recipe lays each field out and knows nothing of
---where a value lives; this recipe reads every value from the described section and writes each
---change back to it.
---@module 'scripts.h3.ui.recipes.settingsPage'

local async = require 'openmw.async'
local core = require 'openmw.core'
local storage = require 'openmw.storage'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local settingsDescription = require 'scripts.h3.settingsPage.description'

local Assert, MathCeil, MathHuge, MathMax, MathMin, Next, SetMetatable, StrFormat, StrGmatch, ToNumber, ToString, Type =
  assert,
  math.ceil,
  math.huge,
  math.max,
  math.min,
  next,
  setmetatable,
  string.format,
  string.gmatch,
  tonumber,
  tostring,
  type

local AsyncCallback, L10n, PlayerSection, UiAlignment, UtilVector2 =
  async.callback, core.l10n, storage.playerSection, ui.ALIGNMENT, util.vector2

local Describe, Enabled, IsDescribed, Limits, Valid =
  settingsDescription.describe,
  settingsDescription.enabled,
  settingsDescription.isDescribed,
  settingsDescription.limits,
  settingsDescription.valid

local DefaultSize = UtilVector2(900, 640)

-- The scroll bar's room, the space beside the rows, and the width past which a row only puts its
-- control further from its name.
local BarRoom, Edge, WidestRow = 18, 12, 760

-- The height of a heading and of a field. Lua cannot measure a layout, so each row is given its
-- place.
local HeadingHeight, FieldHeight = 36, 34

-- A name wraps beside its control, and an explanation at the bottom of the page. The height of
-- either is the lines it is reckoned to take: one for each line written, and one more for each
-- time a line is longer than its room is wide, at the width an average letter of the interface
-- font has. The reckoning errs on the side of room.
local LineHeight, LetterWidth, HelpGap = 18, 8.4, 6

-- The text sizes those numbers are for. The player chooses both, and every one of them follows.
local DrawnTextSize, DrawnHeaderSize = 16, 18

-- A framed field, and the buttons that step a number.
local FrameHeight, FramePadding, NumberWidth, TextWidth, StepWidth, StepGap = 24, 3, 84, 190, 28, 4

-- The room a field's control and its reset button take from the row; its name has the rest. A
-- selector is as wide as its longest option, which is added to what its arrows take.
local ResetRoom, ResetHeight, NarrowestName = 106, 26, 120
local ControlGap = 10
local ControlRoom = {
  toggle = 60,
  numberInput = NumberWidth + 2 * (StepWidth + StepGap) + ControlGap,
  textInput = TextWidth + ControlGap,
  slider = 210,
  selector = 70,
}

---@param text string
---@param width number
---@return integer
local function linesOf(text, width)
  local lines = 0
  for line in StrGmatch(StrFormat('%s\n', text), '(.-)\n') do
    lines = lines + MathMax(1, MathCeil(#line * LetterWidth / width))
  end

  return lines
end

---The width of the longest option a selector offers.
---@param group H3UI.SettingsGroupDescription
---@param field H3UI.SettingsFieldDescription
---@return number
local function optionWidth(group, field)
  local names, longest = L10n(group.l10n), 0
  local options = field.options --[[@as string[] ]]
  for index = 1, #options do
    longest = MathMax(longest, #names(options[index]))
  end

  return longest * LetterWidth
end

---How far one press moves a number: its step, or a twentieth of its range, or one.
---@param field H3UI.SettingsFieldDescription
---@return number
local function stepOf(field)
  if field.step then return field.step end
  local range = field.max - field.min
  if field.integer or range == MathHuge then return 1 end

  return range / 20
end

---Whether a layout is another, or holds it.
---@param layout openmw.ui.Layout
---@param target openmw.ui.Layout
---@return boolean
local function holds(layout, target)
  if layout == target then return true end

  local content = layout.content
  if not content then return false end
  for index = 1, #content do
    local child = content[index]
    if Type(child) ~= 'table' then child = child.layout end
    if child and holds(child, target) then return true end
  end

  return false
end

---The width a field's name may take before it wraps.
---@param group H3UI.SettingsGroupDescription
---@param field H3UI.SettingsFieldDescription
---@param rowWidth number
---@param scale number
---@return number
local function nameWidth(group, field, rowWidth, scale)
  if field.kind == 'header' then return rowWidth end

  local room = ControlRoom[field.kind] or field.width + ControlGap
  if field.kind == 'selector' then room = room + optionWidth(group, field) end

  return MathMax(NarrowestName, rowWidth - (room + ResetRoom) * scale)
end

---Whether a field has anything to be put back to. What only the engine's page draws is its own.
---@param field H3UI.SettingsFieldDescription
---@return boolean
local function resettable(field)
  return field.kind ~= 'engine' and (field.default ~= nil or field.reset ~= nil)
end

---Whether a field shows its default already, so that there is nothing to put back.
---@param field H3UI.SettingsFieldDescription
---@param value any
---@return boolean
local function isDefault(field, value)
  if field.isDefault then return field.isDefault() end
  if field.default == nil then return false end

  return value == (field.get and field.get(field.default) or field.default)
end

local NumberFormat = '%.6g'

local WeakKeys = { __mode = 'k' }

-- The pages that show each section, for as long as something still holds their layouts. A
-- section is subscribed to once: the engine has no way to stop listening.
---@type table<string, table<H3UI.SettingsPageState, boolean>>
local Watching = {}

---@param sectionKey string
---@param state H3UI.SettingsPageState
---@return nil
local function watch(sectionKey, state)
  local pages = Watching[sectionKey]
  if not pages then
    pages = SetMetatable({}, WeakKeys)
    Watching[sectionKey] = pages
    PlayerSection(sectionKey):subscribe(async:callback(
      ---@param _ string
      ---@param key? string The key that changed; nil when the whole section did.
      ---@return nil
      function(_, key)
        for page in Next, pages do
          page.changed(sectionKey, key)
        end
      end
    ))
  end

  pages[state] = true
end

---@param spec H3UI.SettingsPageOptions
---@return H3UI.SettingsGroupDescription[]
local function groupsOf(spec)
  local given = spec.groups
  Assert(Type(given) == 'table' and #given > 0, 'H3 UI settingsPage requires a list of groups')

  local groups, seen = {}, {}
  for index = 1, #given do
    local group = given[index]
    if not IsDescribed(group) then
      ---@cast group H3UI.SettingsGroupOptions
      group = Describe(group)
    end
    ---@cast group H3UI.SettingsGroupDescription
    Assert(
      not seen[group.key],
      StrFormat('H3 UI settingsPage: group %s is listed twice', group.key)
    )
    seen[group.key], groups[index] = true, group
  end

  return groups
end

---@param ctx H3UI.RecipeContext
---@param spec H3UI.SettingsPageOptions
---@return openmw.ui.Layout
local function settingsPage(ctx, spec)
  local groups = groupsOf(spec)
  local size = spec.size or DefaultSize
  local token = ctx.theme.token
  local scale = token 'textSize.normal' / DrawnTextSize
  local headingHeight = HeadingHeight * MathMax(scale, token 'textSize.header' / DrawnHeaderSize)
  local fieldHeight, lineHeight = FieldHeight * scale, LineHeight * scale
  local resetSize = UtilVector2((ResetRoom - ControlGap) * scale, ResetHeight * scale)
  local rowWidth = MathMin(size.x - BarRoom - 2 * Edge, WidestRow * scale)
  local interface, own = L10n 'Interface', L10n 'H3'

  -- What the controls' own functions hold, so the page is followed for as long as it is shown.
  ---@type H3UI.SettingsPageState
  ---@diagnostic disable-next-line: missing-fields
  local state = {}

  ---@type H3UI.SettingsPageRow[]
  local rows = {}
  ---@type table<string, table<string, H3UI.SettingsPageRow>>
  local rowOf = {}
  ---@type openmw.ui.Layout[]
  local layouts = {}
  local body
  ---@type fun(row: H3UI.SettingsPageRow): openmw.ui.Layout
  local build

  ---@param group H3UI.SettingsGroupDescription
  ---@return fun(key: string): any
  local function reader(group)
    local section = PlayerSection(group.key)
    return function(key) return section:get(key) end
  end

  ---@param group H3UI.SettingsGroupDescription
  ---@param field H3UI.SettingsFieldDescription
  ---@param value any
  ---@return nil
  local function store(group, field, value)
    local section = PlayerSection(group.key)
    local function set(stored) section:set(field.key, stored) end
    if field.set then return field.set(value, set) end
    set(value)
  end

  ---Write a value a control reported. One the section holds already is not written again, which
  ---is what ends the round a write, its notice and a redrawn control would otherwise make.
  ---@param group H3UI.SettingsGroupDescription
  ---@param field H3UI.SettingsFieldDescription
  ---@param value any
  ---@return nil
  local function write(group, field, value)
    local section = PlayerSection(group.key)
    -- What a custom field offers is its own to check; its `get` reads stored values, not new ones.
    if field.kind ~= 'custom' then value = Valid(field, value, reader(group)) end
    if section:get(field.key) == value then return end

    -- The other controls show their new value already; a custom one is drawn again for it.
    if field.kind ~= 'custom' then state.shown(group.key, field.key, value) end
    store(group, field, value)
  end

  ---Put one field, or every field of a group, back to its default. The value is written and the
  ---row is drawn again when storage says so, as for a change made anywhere else.
  ---@param group H3UI.SettingsGroupDescription
  ---@param only? H3UI.SettingsFieldDescription
  ---@return nil
  local function reset(group, only)
    if not only and group.reset then return group.reset() end

    local section = PlayerSection(group.key)
    for index = 1, #group.fields do
      local field = group.fields[index]
      if not only or field == only then
        if field.reset then
          field.reset()
        elseif resettable(field) and section:get(field.key) ~= field.default then
          store(group, field, field.default)
        end
      end
    end
  end

  ---The button that puts a field back, while there is anything to put back.
  ---@param row H3UI.SettingsPageRow
  ---@param value any
  ---@return openmw.ui.Layout[]
  local function resetButton(row, value)
    local group, field = row.group, row.field --[[@as H3UI.SettingsFieldDescription]]
    -- A field that cannot be changed now cannot be put back either.
    row.resets = resettable(field) and not isDefault(field, value) and Enabled(field, reader(group))
    if not row.resets then return {} end

    return {
      ctx.button {
        role = 'reset',
        name = 'reset_field',
        label = own 'settings_reset_field',
        props = { size = resetSize },
        events = spec.controlEvents,
        onActivate = function()
          reset(group, field)
          return true
        end,
      },
    }
  end

  ---A text or number field in a frame.
  ---@param kind 'numberInput'|'textInput'
  ---@param width number
  ---@param options table
  ---@return openmw.ui.Layout
  local function framed(kind, width, options)
    options.role = 'control'
    options.name = 'value'
    options.events = spec.controlEvents
    options.props = {
      autoSize = false,
      size = UtilVector2(width * scale - 2 * FramePadding, FrameHeight * scale - 2 * FramePadding),
    }

    return ctx.box {
      name = 'frame',
      padding = FramePadding,
      props = { size = UtilVector2(width * scale, FrameHeight * scale) },
      children = { ctx.component(kind, options) },
    }
  end

  ---A number to type, between two buttons that step it: nobody can type with a controller.
  ---@param row H3UI.SettingsPageRow
  ---@param value number
  ---@return openmw.ui.Layout
  local function number(row, value)
    local group, field = row.group, row.field --[[@as H3UI.SettingsFieldDescription]]
    local read = reader(group)
    local min, max = Limits(field, read)

    ---@param name string
    ---@param label string
    ---@param change number
    ---@return openmw.ui.Layout
    local function stepper(name, label, change)
      return ctx.button {
        role = 'step',
        name = name,
        label = label,
        props = { size = UtilVector2(StepWidth * scale, FrameHeight * scale) },
        events = spec.controlEvents,
        onActivate = function()
          local section = PlayerSection(group.key)
          local stored = section:get(field.key)
          local now = Valid(field, stored, read)
          -- Adding steps up leaves digits nobody chose: 0.1 three times is not 0.3.
          local next = Valid(field, ToNumber(StrFormat(NumberFormat, now + change)), read)
          if next ~= stored then store(group, field, next) end
          return true
        end,
      }
    end

    local step = stepOf(field)
    return ctx.row {
      gap = StepGap,
      props = { arrange = UiAlignment.Center },
      children = {
        stepper('less', '-', -step),
        framed('numberInput', NumberWidth, {
          value = value,
          min = min,
          max = max < min and min or max,
          integer = field.integer,
          focusable = false,
          -- A number is written when its editing ends, not on every key.
          onCommit = function(next) write(group, field, next) end,
        }),
        stepper('more', '+', step),
      },
    }
  end

  ---@param row H3UI.SettingsPageRow
  ---@param value any
  ---@return H3UI.SettingsField
  local function control(row, value)
    local group, field = row.group, row.field --[[@as H3UI.SettingsFieldDescription]]
    local read = reader(group)
    local kind = field.kind

    local enabled = Enabled(field, read)
    if kind == 'custom' then
      return {
        kind = kind,
        layout = field.build {
          ui = ctx,
          value = value,
          enabled = enabled,
          width = field.width * scale,
          height = row.controlHeight,
          events = spec.controlEvents,
          set = function(next) write(group, field, next) end,
          redraw = function()
            row.layout = build(row)
            layouts[row.index] = row.layout
            ctx.setChildren(body, layouts)
          end,
        },
      }
    end

    if not enabled then
      local shown = value
      if kind == 'toggle' then
        shown = interface(value and 'Yes' or 'No')
      elseif kind == 'selector' then
        shown = L10n(group.l10n)(value)
      elseif Type(value) == 'number' then
        shown = StrFormat(NumberFormat, value)
      end

      return {
        kind = 'custom',
        layout = ctx.text { role = 'disabled', tone = 'muted', text = ToString(shown) },
      }
    end

    if kind == 'toggle' then
      return {
        kind = kind,
        value = value,
        onLabel = interface 'Yes',
        offLabel = interface 'No',
        onChange = function(next) write(group, field, next) end,
      }
    end

    if kind == 'numberInput' then return { kind = 'custom', layout = number(row, value) } end

    if kind == 'slider' then
      local min, max = Limits(field, read)
      return {
        kind = kind,
        value = value,
        min = min,
        max = max < min and min or max,
        step = field.step,
        onChange = function(next) write(group, field, next) end,
      }
    end

    if kind == 'selector' then
      local options = field.options --[[@as string[] ]]
      local names = L10n(group.l10n)
      local items, selected = {}, 1
      for index = 1, #options do
        items[index] = names(options[index])
        if options[index] == value then selected = index end
      end

      return {
        kind = 'custom',
        layout = ctx.component('selector', {
          role = 'control',
          items = items,
          selected = selected,
          events = spec.controlEvents,
          -- The arrows stay where they are when the option changes.
          labelProps = {
            autoSize = false,
            size = UtilVector2(optionWidth(group, field) * scale, lineHeight),
            textAlignH = UiAlignment.Center,
          },
          onSelect = function(index) write(group, field, options[index]) end,
        }),
      }
    end

    return {
      kind = 'custom',
      layout = framed('textInput', TextWidth, {
        text = value,
        onCommit = function(next) write(group, field, next) end,
      }),
    }
  end

  ---@param row H3UI.SettingsPageRow
  ---@return openmw.ui.Layout
  build = function(row)
    local group, field = row.group, row.field
    local names = L10n(group.l10n)
    local props =
      { position = UtilVector2(Edge, row.top), size = UtilVector2(rowWidth, row.height) }
    local rowProps = {
      autoSize = false,
      size = props.size,
      arrange = UiAlignment.Center,
    }
    local events = {
      focusGain = AsyncCallback(async, function()
        state.pointed = row
        state.explain()
      end),
      focusLoss = AsyncCallback(async, function()
        if state.pointed == row then state.pointed = nil end
        state.explain()
      end),
    }

    if not field then
      return ctx.column {
        role = 'group',
        name = StrFormat('group_%s', group.key),
        props = props,
        events = events,
        gap = 0,
        children = {
          ctx.row {
            props = rowProps,
            children = {
              ctx.text { role = 'title', text = names(group.name), external = { grow = 1 } },
              ctx.button {
                role = 'reset',
                name = 'reset_group',
                label = own 'settings_reset_group',
                events = spec.controlEvents,
                onActivate = function()
                  reset(group)
                  return true
                end,
              },
            },
          },
        },
      }
    end

    if field.kind == 'header' then
      return ctx.column {
        role = 'group',
        name = StrFormat('header_%d', row.index),
        props = props,
        events = events,
        gap = 0,
        children = {
          ctx.row {
            props = rowProps,
            children = { ctx.text { role = 'title', text = names(field.name) } },
          },
        },
      }
    end

    local value = Valid(field, PlayerSection(group.key):get(field.key), reader(group))
    row.shown = value

    local described = control(row, value) --[[@as table]]
    described.label = names(field.name)
    described.labelExternal = { grow = 1 }
    described.labelProps = {
      autoSize = false,
      multiline = true,
      wordWrap = true,
      size = UtilVector2(row.nameWidth, row.nameLines * lineHeight),
      textColor = not Enabled(field, reader(group)) and token 'color.disabled' or nil,
    }
    described.rowName = field.key
    described.rowProps = rowProps
    if described.kind ~= 'custom' then
      ---@diagnostic disable-next-line: inject-field
      described.events = spec.controlEvents
    end

    -- The button's room is kept without it, so controls line up and stay where they are.
    row.resetRoom = ctx.row {
      name = 'reset',
      props = { autoSize = false, size = resetSize },
      children = resetButton(row, value),
    }
    described.actions = { row.resetRoom }

    return ctx.settings {
      name = StrFormat('field_%s_%s', group.key, field.key),
      props = props,
      events = events,
      gap = 0,
      fields = { described },
    }
  end

  ---@param width number
  ---@param height number
  ---@return openmw.ui.Layout
  local function explanation(width, height)
    local row = state.pointed or state.focused or rows[1]

    return ctx.text {
      role = 'description',
      name = 'explanation',
      text = row.explanation,
      props = {
        autoSize = false,
        multiline = true,
        wordWrap = true,
        size = UtilVector2(width, height),
      },
    }
  end

  local top = 0
  for groupIndex = 1, #groups do
    local group = groups[groupIndex]
    local names = L10n(group.l10n)
    -- A field with nothing to say for itself has what its header says, or else its group.
    local groupAbout = group.description and names(group.description) or ''
    local headerAbout = groupAbout
    rows[#rows + 1] = { group = group, top = top, height = headingHeight, explanation = groupAbout }
    top = top + headingHeight

    rowOf[group.key] = {}
    for fieldIndex = 1, #group.fields do
      local field = group.fields[fieldIndex]
      if field.kind ~= 'engine' then
        local about = field.description and names(field.description)
        if field.kind == 'header' then headerAbout = about or groupAbout end

        local wide = nameWidth(group, field, rowWidth, scale)
        local lines = linesOf(names(field.name), wide / scale)
        local line = field.kind == 'header' and headingHeight or fieldHeight
        local controlHeight = field.height and field.height * scale or line - ControlGap
        local height = MathMax(line + (lines - 1) * lineHeight, controlHeight + ControlGap)
        local row = {
          group = group,
          field = field,
          top = top,
          height = height,
          controlHeight = controlHeight,
          explanation = about or headerAbout,
          nameWidth = wide,
          nameLines = lines,
        }
        rows[#rows + 1] = row
        if field.key then rowOf[group.key][field.key] = row end
        top = top + height
      end
    end
  end

  -- The bottom of the page has room for the longest explanation.
  local helpWidth, helpLines = size.x - 2 * Edge, 0
  for index = 1, #rows do
    local text = rows[index].explanation
    if text ~= '' then helpLines = MathMax(helpLines, linesOf(text, helpWidth / scale)) end
  end
  local helpHeight = helpLines > 0 and helpLines * lineHeight + 2 * HelpGap or 0
  local help

  for index = 1, #rows do
    local row = rows[index]
    row.index = index
    row.layout = build(row)
    layouts[index] = row.layout
  end

  ---The control that reported a value shows it already; only what leans on it is drawn again.
  ---@param groupKey string
  ---@param key string
  ---@param value any
  ---@return nil
  function state.shown(groupKey, key, value)
    local row = rowOf[groupKey][key]
    row.shown = value
    if row.resets == isDefault(row.field, value) then
      ctx.setChildren(row.resetRoom, resetButton(row, value))
    end
  end

  local explained = rows[1]
  ---Say more about the row the pointer is on, or else the one that has focus.
  ---@return nil
  function state.explain()
    local row = state.pointed or state.focused or rows[1]
    if not help or row.explanation == explained.explanation then return end
    explained = row
    ctx.setChildren(help, { explanation(helpWidth, helpHeight - 2 * HelpGap) })
  end

  if spec.followFocus then
    spec.followFocus(
      ---@param layout? openmw.ui.Layout The control that has focus now.
      ---@return nil
      function(layout)
        local focused
        for index = 1, layout and #rows or 0 do
          local row = rows[index]
          if
            holds(row.layout --[[@as openmw.ui.Layout]], layout --[[@as openmw.ui.Layout]])
          then
            focused = row
          end
        end
        if focused == state.focused then return end
        state.pointed, state.focused = nil, focused
        state.explain()
      end
    )
  end

  ---A value of a section this page shows was written, here or anywhere else. The row is drawn
  ---again when it shows another value, and so is every field that leans on it; a notice that
  ---brings nothing new changes nothing.
  ---@param groupKey string
  ---@param key? string
  ---@return nil
  function state.changed(groupKey, key)
    local fields = rowOf[groupKey]
    local group
    for index = 1, #groups do
      if groups[index].key == groupKey then group = groups[index] end
    end

    local section = PlayerSection(groupKey)
    local read = reader(group)
    local redraw, any = {}, false

    ---@param fieldKey string
    ---@return nil
    local function follow(fieldKey)
      local row = fields[fieldKey]
      if not row then return end

      local stored = section:get(fieldKey)
      if row.settled and stored == row.heard then return end
      row.settled, row.heard = true, stored

      if Valid(row.field, stored, read) ~= row.shown then redraw[fieldKey] = true end
      local dependents = group.dependents[fieldKey]
      for index = 1, dependents and #dependents or 0 do
        redraw[dependents[index]] = true
      end
    end

    if key then
      follow(key)
    else
      for fieldKey in Next, fields do
        follow(fieldKey)
      end
    end

    for fieldKey in Next, redraw do
      local row = fields[fieldKey]
      if row then
        row.layout = build(row)
        layouts[row.index] = row.layout
        any = true
      end
    end

    if any then ctx.setChildren(body, layouts) end
  end

  for index = 1, #groups do
    watch(groups[index].key, state)
  end

  body = ctx.scroll {
    role = 'body',
    name = 'body',
    props = { size = UtilVector2(size.x, size.y - helpHeight) },
    contentSize = top,
    offset = spec.offset,
    onScroll = spec.onScroll,
    children = layouts,
  }

  local children = { body }
  if helpHeight > 0 then
    help = ctx.column {
      name = 'help',
      props = {
        autoSize = false,
        position = UtilVector2(Edge, size.y - helpHeight + 2 * HelpGap),
        size = UtilVector2(helpWidth, helpHeight - 2 * HelpGap),
      },
      children = { explanation(helpWidth, helpHeight - 2 * HelpGap) },
    }
    children[2] = ctx.divider {
      length = helpWidth,
      props = { position = UtilVector2(Edge, size.y - helpHeight + HelpGap) },
    }
    children[3] = help
  end

  return ctx.component('widget', {
    role = 'root',
    name = spec.name,
    props = { size = size },
    external = spec.external,
    events = spec.events,
    children = children,
  })
end

return settingsPage
