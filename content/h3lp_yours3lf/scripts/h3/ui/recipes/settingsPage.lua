---@omw-context menu|player

---Settings pages bound to storage: the `settings` recipe lays each field out and knows nothing of
---where a value lives; this recipe reads every value from the described section and writes each
---change back to it.
---@module 'scripts.h3.ui.recipes.settingsPage'

local async = require 'openmw.async'
local core = require 'openmw.core'
local storage = require 'openmw.storage'
local util = require 'openmw.util'

local settingsDescription = require 'scripts.h3.settingsPage.description'

local Assert, MathCeil, MathMax, Next, SetMetatable, StrFormat, StrGmatch, ToString, Type =
  assert, math.ceil, math.max, next, setmetatable, string.format, string.gmatch, tostring, type

local L10n, PlayerSection, UtilVector2 = core.l10n, storage.playerSection, util.vector2

local Describe, Enabled, IsDescribed, Limits, Valid =
  settingsDescription.describe,
  settingsDescription.enabled,
  settingsDescription.isDescribed,
  settingsDescription.limits,
  settingsDescription.valid

local DefaultSize = UtilVector2(900, 640)

-- The scroll bar's room, and the height of a group's heading and of a field. Lua cannot measure
-- a layout, so each row is given its place.
local BarRoom, HeadingHeight, FieldHeight = 18, 36, 34

-- A description wraps under its row, and a name wraps beside its control. The height of either is
-- the lines it is reckoned to take: one for each line written, and one more for each time a line
-- is longer than its room is wide, at the width an average letter of the interface font has. The
-- reckoning errs on the side of room.
local LineHeight, DescriptionGap, LetterWidth = 18, 4, 8.4

-- The text sizes those numbers are for. The player chooses both, and every one of them follows.
local DrawnTextSize, DrawnHeaderSize = 16, 18

-- The room a field's control and its reset button take from the row; its name has the rest. A
-- selector is as wide as its longest option, which is added to what its arrows take.
local ResetRoom, ResetHeight, NarrowestName = 106, 26, 120
local ControlGap = 10
local ControlRoom = { toggle = 60, numberInput = 160, textInput = 160, slider = 210, selector = 70 }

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

---@param text? string
---@param width number
---@param scale number How large text is drawn, against the size the numbers above are for.
---@return number
local function descriptionHeight(text, width, scale)
  if not text then return 0 end

  return linesOf(text, width / scale) * LineHeight * scale + DescriptionGap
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
  if field.kind == 'selector' then
    local names, longest = L10n(group.l10n), 0
    local options = field.options --[[@as string[] ]]
    for index = 1, #options do
      longest = MathMax(longest, #names(options[index]))
    end
    room = room + longest * LetterWidth
  end

  return MathMax(NarrowestName, rowWidth - (room + ResetRoom) * scale)
end

---Whether a field has anything to be put back to. What only the engine's page draws is its own.
---@param field H3UI.SettingsFieldDescription
---@return boolean
local function resettable(field)
  return field.kind ~= 'engine' and (field.default ~= nil or field.reset ~= nil)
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
  local rowWidth = size.x - BarRoom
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
  local page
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
            ctx.setChildren(page, layouts)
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

      return { kind = 'custom', layout = ctx.text { role = 'disabled', text = ToString(shown) } }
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

    if kind == 'numberInput' or kind == 'slider' then
      local min, max = Limits(field, read)
      local result = {
        kind = kind,
        value = value,
        min = min,
        max = max < min and min or max,
        step = field.step,
      }
      if kind == 'slider' then
        result.onChange = function(next) write(group, field, next) end
      else
        -- A number is written when its editing ends, not on every key.
        result.integer = field.integer
        result.onCommit = function(next) write(group, field, next) end
      end

      return result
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
        kind = kind,
        items = items,
        selected = selected,
        onSelect = function(index) write(group, field, options[index]) end,
      }
    end

    return {
      kind = kind,
      text = value,
      onCommit = function(next) write(group, field, next) end,
    }
  end

  ---@param row H3UI.SettingsPageRow
  ---@return openmw.ui.Layout
  build = function(row)
    local group, field = row.group, row.field
    local names = L10n(group.l10n)
    local props = { position = UtilVector2(0, row.top), size = UtilVector2(rowWidth, row.height) }

    -- A description is as wide as the page and as tall as it was reckoned to be.
    local descriptionProps = {
      autoSize = false,
      multiline = true,
      wordWrap = true,
      size = UtilVector2(rowWidth, row.descriptionHeight),
    }

    if not field then
      return ctx.column {
        role = 'group',
        name = StrFormat('group_%s', group.key),
        props = props,
        gap = 0,
        children = {
          ctx.row {
            props = { size = UtilVector2(rowWidth, 0) },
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
          group.description and ctx.text {
            role = 'description',
            text = names(group.description),
            props = descriptionProps,
          } or nil,
        },
      }
    end

    if field.kind == 'header' then
      return ctx.column {
        role = 'group',
        name = StrFormat('header_%d', row.index),
        props = props,
        gap = 0,
        children = {
          ctx.text {
            role = 'header',
            text = names(field.name),
            props = { size = UtilVector2(rowWidth, headingHeight - DescriptionGap) },
          },
          field.description and ctx.text {
            role = 'description',
            text = names(field.description),
            props = descriptionProps,
          } or nil,
        },
      }
    end

    local value = Valid(field, PlayerSection(group.key):get(field.key), reader(group))
    row.shown = value

    local described = control(row, value) --[[@as table]]
    described.label = names(field.name)
    described.description = field.description and names(field.description) or nil
    described.descriptionProps = descriptionProps
    described.labelExternal = { grow = 1 }
    described.labelProps = {
      autoSize = false,
      multiline = true,
      wordWrap = true,
      size = UtilVector2(row.nameWidth, row.nameLines * lineHeight),
    }
    described.rowName = field.key
    described.rowProps = { size = UtilVector2(rowWidth, 0) }
    if described.kind ~= 'custom' then
      ---@diagnostic disable-next-line: inject-field
      described.events = spec.controlEvents
    end
    if resettable(field) and Enabled(field, reader(group)) then
      -- A field that cannot be changed now cannot be put back either.
      described.actions = {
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
    elseif field.kind == 'custom' then
      -- The button's room is kept, so columns of custom fields line up.
      described.actions = { ctx.spacer { props = { size = resetSize } } }
    end

    return ctx.settings {
      name = StrFormat('field_%s_%s', group.key, field.key),
      props = props,
      gap = 0,
      fields = { described },
    }
  end

  local top = 0
  for groupIndex = 1, #groups do
    local group = groups[groupIndex]
    local names = L10n(group.l10n)
    local about = descriptionHeight(group.description and names(group.description), rowWidth, scale)
    local heading = headingHeight + about
    rows[#rows + 1] = { group = group, top = top, height = heading, descriptionHeight = about }
    top = top + heading

    rowOf[group.key] = {}
    for fieldIndex = 1, #group.fields do
      local field = group.fields[fieldIndex]
      if field.kind ~= 'engine' then
        local wide = nameWidth(group, field, rowWidth, scale)
        local lines = linesOf(names(field.name), wide / scale)
        local fieldAbout =
          descriptionHeight(field.description and names(field.description), rowWidth, scale)
        local line = field.kind == 'header' and headingHeight or fieldHeight
        local controlHeight = field.height and field.height * scale or line - ControlGap
        local height = MathMax(line + (lines - 1) * lineHeight, controlHeight + ControlGap)
          + fieldAbout
        local row = {
          group = group,
          field = field,
          top = top,
          height = height,
          controlHeight = controlHeight,
          descriptionHeight = fieldAbout,
          nameWidth = wide,
          nameLines = lines,
        }
        rows[#rows + 1] = row
        if field.key then rowOf[group.key][field.key] = row end
        top = top + height
      end
    end
  end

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
  function state.shown(groupKey, key, value) rowOf[groupKey][key].shown = value end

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

    if any then ctx.setChildren(page, layouts) end
  end

  for index = 1, #groups do
    watch(groups[index].key, state)
  end

  page = ctx.scroll {
    role = 'root',
    name = spec.name,
    props = { size = size },
    external = spec.external,
    events = spec.events,
    contentSize = top,
    offset = spec.offset,
    onScroll = spec.onScroll,
    children = layouts,
  }

  return page
end

return settingsPage
