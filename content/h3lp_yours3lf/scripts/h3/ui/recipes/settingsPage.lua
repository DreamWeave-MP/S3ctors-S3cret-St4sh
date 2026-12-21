---@omw-context menu|player

---Settings pages bound to storage: the `settings` recipe lays each field out and knows nothing of
---where a value lives; this recipe reads every value from the described section and writes each
---change back to it.
---@module 'scripts.h3.ui.recipes.settingsPage'

local core = require 'openmw.core'
local storage = require 'openmw.storage'
local util = require 'openmw.util'

local settingsDescription = require 'scripts.h3.settingsPage.description'

local Assert, StrFormat, ToString, Type = assert, string.format, tostring, type

local L10n, PlayerSection, UtilVector2 = core.l10n, storage.playerSection, util.vector2

local Describe, Enabled, IsDescribed, Limits, Valid =
  settingsDescription.describe,
  settingsDescription.enabled,
  settingsDescription.isDescribed,
  settingsDescription.limits,
  settingsDescription.valid

local DefaultSize = UtilVector2(900, 640)

-- The scroll bar's room, the height of a group's heading, and of a field with and without a
-- sentence under its name. Lua cannot measure a layout, so each row is given its place.
local BarRoom, HeadingHeight, FieldHeight, DescribedFieldHeight = 18, 36, 34, 52

local NumberFormat = '%.6g'

---@param spec H3UI.SettingsPageOptions
---@return H3UI.SettingsGroupDescription[]
local function groupsOf(spec)
  local given = spec.groups
  Assert(Type(given) == 'table' and #given > 0, 'H3 UI settingsPage requires a list of groups')

  local groups, seen = {}, {}
  for index = 1, #given do
    local group = given[index]
    if not IsDescribed(group) then group = Describe(group) end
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
  local rowWidth = size.x - BarRoom
  local interface = L10n 'Interface'

  ---@type H3UI.SettingsPageRow[]
  local rows = {}
  ---@type table<string, table<string, H3UI.SettingsPageRow>>
  local rowOf = {}
  local page

  ---@param group H3UI.SettingsGroupDescription
  ---@return fun(key: string): any
  local function reader(group)
    local section = PlayerSection(group.key)
    return function(key) return section:get(key) end
  end

  ---Write a value a control reported. One the section holds already is not written again, which
  ---is what ends the round a write, its notice and a redrawn control would otherwise make.
  ---@param group H3UI.SettingsGroupDescription
  ---@param field H3UI.SettingsFieldDescription
  ---@param value any
  ---@return nil
  local function write(group, field, value)
    local section = PlayerSection(group.key)
    value = Valid(field, value, reader(group))
    if section:get(field.key) == value then return end

    rowOf[group.key][field.key].shown = value
    section:set(field.key, value)
  end

  ---@param group H3UI.SettingsGroupDescription
  ---@param field H3UI.SettingsFieldDescription
  ---@param value any
  ---@return H3UI.SettingsField
  local function control(group, field, value)
    local read = reader(group)
    local kind = field.kind

    if not Enabled(field, read) then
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
  local function build(row)
    local group, field = row.group, row.field
    local names = L10n(group.l10n)
    local props = { position = UtilVector2(0, row.top), size = UtilVector2(rowWidth, row.height) }

    if not field then
      return ctx.column {
        role = 'group',
        name = StrFormat('group_%s', group.key),
        props = props,
        children = {
          ctx.text { role = 'title', text = names(group.name) },
          group.description and ctx.text { role = 'description', text = names(group.description) }
            or nil,
        },
      }
    end

    local value = Valid(field, PlayerSection(group.key):get(field.key), reader(group))
    row.shown = value

    local described = control(group, field, value)
    described.label = names(field.name)
    described.description = field.description and names(field.description) or nil
    described.labelExternal = { grow = 1 }
    described.rowName = field.key
    described.rowProps = { size = UtilVector2(rowWidth, 0) }
    if described.kind ~= 'custom' then described.events = spec.controlEvents end

    return ctx.settings {
      name = StrFormat('field_%s_%s', group.key, field.key),
      props = props,
      fields = { described },
    }
  end

  local top = 0
  for groupIndex = 1, #groups do
    local group = groups[groupIndex]
    local heading = group.description and DescribedFieldHeight or HeadingHeight
    rows[#rows + 1] = { group = group, top = top, height = heading }
    top = top + heading

    rowOf[group.key] = {}
    for fieldIndex = 1, #group.fields do
      local field = group.fields[fieldIndex]
      local height = field.description and DescribedFieldHeight or FieldHeight
      local row = { group = group, field = field, top = top, height = height }
      rows[#rows + 1], rowOf[group.key][field.key] = row, row
      top = top + height
    end
  end

  local layouts = {}
  for index = 1, #rows do
    local row = rows[index]
    row.layout = build(row)
    layouts[index] = row.layout
  end

  page = ctx.scroll {
    role = 'root',
    name = spec.name,
    props = { size = size },
    external = spec.external,
    events = spec.events,
    contentSize = top,
    children = layouts,
  }

  return page
end

return settingsPage
