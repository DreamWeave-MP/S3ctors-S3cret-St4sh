---@omw-context menu|player

---A settings group described once as data: what is stored, where, within which limits and under
---which names. Nothing here reads or writes storage; the page and the engine's own settings
---registration are both made from what `describe` returns.
---@module 'scripts.h3.settingsPage.description'

local Error, MathFloor, MathHuge, Next, StrFormat, ToString, Type =
  error, math.floor, math.huge, next, string.format, tostring, type

-- The Lua type each kind of field stores.
local StoredType = {
  toggle = 'boolean',
  slider = 'number',
  numberInput = 'number',
  selector = 'string',
  textInput = 'string',
}

-- The engine's renderer for each kind, for the group as its own settings page draws it.
local EngineRenderer = {
  toggle = 'checkbox',
  slider = 'number',
  numberInput = 'number',
  selector = 'select',
  textInput = 'textLine',
}

-- The kinds whose value, if they have one, is their own affair: a title above the fields after
-- it, a field that draws its own control, and one only the engine's settings page draws.
local Unchecked = { header = true, custom = true, engine = true }

---@param group string
---@param message string
---@param ... any
---@return nil
local function fail(group, message, ...)
  Error(StrFormat('H3 UI settings group %s: %s', group, StrFormat(message, ...)), 0)
end

---@param value any
---@return boolean
local function isText(value) return Type(value) == 'string' and value ~= '' end

---@param value any
---@return boolean
local function isWhole(value) return Type(value) == 'number' and MathFloor(value) == value end

-- A limit taken from another field of the group: that field's value plus an offset.
---@param group string
---@param field H3UI.SettingsFieldOptions
---@param name 'minFrom'|'maxFrom'
---@param byKey table<string, H3UI.SettingsFieldDescription>
---@return H3UI.SettingsLimitSource?
local function limitSource(group, field, name, byKey)
  local source = field[name]
  if source == nil then return nil end

  if Type(source) ~= 'table' or not isText(source.key) then
    fail(group, 'field %s: %s must name a field as { key = ..., offset = ... }', field.key, name)
  end
  local other = byKey[source.key]
  if not other or StoredType[other.kind] ~= 'number' then
    fail(group, 'field %s: %s names %s, which is not a number field', field.key, name, source.key)
  end
  if source.key == field.key then
    fail(group, 'field %s: %s names the field itself', field.key, name)
  end
  if source.offset ~= nil and Type(source.offset) ~= 'number' then
    fail(group, 'field %s: the offset of %s must be a number', field.key, name)
  end

  return { key = source.key, offset = source.offset or 0 }
end

-- What only a field that draws its own control may say, and the type it must have.
local CustomOnly = {
  build = 'function',
  get = 'function',
  set = 'function',
  reset = 'function',
  isDefault = 'function',
  width = 'number',
  height = 'number',
  dependsOn = 'table',
}

---@param group string
---@param field H3UI.SettingsFieldOptions
---@param result H3UI.SettingsFieldDescription
---@return H3UI.SettingsFieldDescription
local function describeCustom(group, field, result)
  local key = field.key
  for option, expected in Next, CustomOnly do
    local value = field[option]
    if value ~= nil and Type(value) ~= expected then
      fail(group, 'field %s: %s must be a %s', key, option, expected)
    end
    result[option] = value
  end
  if not field.build then fail(group, 'field %s: a custom field needs build', key) end
  if not field.width or field.width <= 0 then
    fail(group, 'field %s: a custom field needs a width', key)
  end
  -- The engine owns every default, and has no way to draw a value it is given no renderer for.
  if field.default ~= nil and not isText(field.renderer) then
    fail(group, 'field %s: a custom field with a default needs a renderer', key)
  end

  result.default = field.default
  result.renderer, result.argument = field.renderer, field.argument
  return result
end

---@param group string
---@param field H3UI.SettingsFieldOptions
---@return H3UI.SettingsFieldDescription
local function describeField(group, field)
  local key = field.key
  local stored = StoredType[field.kind]
  if not stored and not Unchecked[field.kind] then
    fail(group, 'field %s has an unknown kind: %s', key, ToString(field.kind))
  end
  if not isText(field.name) then fail(group, 'field %s has no name', key) end
  if field.description ~= nil and not isText(field.description) then
    fail(group, 'field %s: description must be a localisation key', key)
  end
  if field.kind ~= 'custom' then
    for option in Next, CustomOnly do
      if field[option] ~= nil then
        fail(group, 'field %s: only a custom field takes %s', key, option)
      end
    end
  end

  if not stored then
    local result = {
      key = key,
      kind = field.kind,
      name = field.name,
      description = field.description,
    }
    if field.kind == 'custom' then return describeCustom(group, field, result) end
    if field.kind == 'engine' then
      if not isText(field.renderer) then fail(group, 'field %s has no renderer', key) end
      if field.default == nil then fail(group, 'field %s has no default', key) end
      result.default, result.renderer, result.argument =
        field.default, field.renderer, field.argument
    end
    return result
  end

  if field.default == nil then fail(group, 'field %s has no default', key) end
  if Type(field.default) ~= stored then
    fail(group, 'field %s: the default of a %s must be a %s', key, field.kind, stored)
  end

  local result = {
    key = key,
    kind = field.kind,
    name = field.name,
    description = field.description,
    default = field.default,
  }

  if stored == 'number' then
    local min, max = field.min, field.max
    if field.kind == 'slider' and (Type(min) ~= 'number' or Type(max) ~= 'number') then
      fail(group, 'field %s: a slider needs min and max', key)
    end
    if min ~= nil and Type(min) ~= 'number' then
      fail(group, 'field %s: min must be a number', key)
    end
    if max ~= nil and Type(max) ~= 'number' then
      fail(group, 'field %s: max must be a number', key)
    end
    min, max = min or -MathHuge, max or MathHuge
    if min > max then fail(group, 'field %s: min is above max', key) end
    if field.default < min or field.default > max then
      fail(group, 'field %s: the default %s is outside %s to %s', key, field.default, min, max)
    end
    if field.step ~= nil and (Type(field.step) ~= 'number' or field.step <= 0) then
      fail(group, 'field %s: step must be a number above zero', key)
    end
    if field.integer ~= nil and Type(field.integer) ~= 'boolean' then
      fail(group, 'field %s: integer must be true or false', key)
    end
    if field.integer and not isWhole(field.default) then
      fail(group, 'field %s: the default of a whole-number field must be whole', key)
    end
    result.min, result.max = min, max
    result.step, result.integer = field.step, field.integer == true
  elseif field.kind == 'selector' then
    local options = field.options
    if Type(options) ~= 'table' or #options == 0 then
      fail(group, 'field %s: a selector needs a list of options', key)
    end
    ---@cast options string[]
    local found, copy, seen = false, {}, {}
    for index = 1, #options do
      local option = options[index]
      if not isText(option) then fail(group, 'field %s: option %d is not a name', key, index) end
      if seen[option] then fail(group, 'field %s: option %s is listed twice', key, option) end
      seen[option], copy[index] = true, option
      found = found or option == field.default
    end
    if not found then
      fail(group, 'field %s: the default %s is not among the options', key, field.default)
    end
    result.options = copy
  end

  return result
end

---Check a description and return the form the page and the engine registration are made from.
---Every mistake raises here, with the group and the field in the message.
---@param description H3UI.SettingsGroupOptions
---@return H3UI.SettingsGroupDescription
local function describe(description)
  if Type(description) ~= 'table' then Error('H3 UI settings description must be a table', 0) end

  local group = description.key
  if not isText(group) then Error('H3 UI settings description has no section key', 0) end
  ---@cast group string
  local scope = description.scope or 'player'
  if scope == 'global' then
    fail(group, 'global sections are not supported yet; only a player section can be described')
  end
  if scope ~= 'player' then fail(group, 'unknown storage scope: %s', ToString(scope)) end
  if not isText(description.l10n) then fail(group, 'no localisation context') end
  if not isText(description.name) then fail(group, 'no name') end
  if description.description ~= nil and not isText(description.description) then
    fail(group, 'description must be a localisation key')
  end
  if description.permanentStorage ~= nil and Type(description.permanentStorage) ~= 'boolean' then
    fail(group, 'permanentStorage must be true or false')
  end

  if description.reset ~= nil and Type(description.reset) ~= 'function' then
    fail(group, 'reset must be a function')
  end

  local fields = description.fields
  if Type(fields) ~= 'table' or #fields == 0 then fail(group, 'no fields') end

  local list, byKey = {}, {}
  for index = 1, #fields do
    local field = fields[index]
    if Type(field) ~= 'table' then fail(group, 'field %d has no key', index) end
    if field.kind == 'header' then
      if field.key ~= nil then
        fail(group, 'field %d: a header stores nothing under a key', index)
      end
      if not isText(field.name) then fail(group, 'field %d: a header needs a name', index) end
      list[index] = describeField(group, field)
    else
      if not isText(field.key) then fail(group, 'field %d has no key', index) end
      if byKey[field.key] then fail(group, 'field %s is described twice', field.key) end
      local described = describeField(group, field)
      list[index], byKey[field.key] = described, described
    end
  end

  -- What a field leans on, and so which fields to draw again when one changes.
  local dependents = {}
  local function depends(field, on)
    local those = dependents[on] or {}
    those[#those + 1], dependents[on] = field.key, those
  end

  for index = 1, #fields do
    local field, described = fields[index], list[index]
    local enabledBy = field.enabledBy
    if enabledBy ~= nil then
      local other, when = byKey[enabledBy], field.enabledWhen
      if when == nil then
        if not other or other.kind ~= 'toggle' or enabledBy == field.key then
          fail(group, 'field %s: enabledBy must name another toggle of the group', field.key)
        end
        when = true
      elseif not other or not StoredType[other.kind] or enabledBy == field.key then
        fail(group, 'field %s: enabledBy must name another field of the group', field.key)
      elseif Type(when) ~= StoredType[other.kind] then
        fail(group, 'field %s: enabledWhen is not a value of %s', field.key, enabledBy)
      elseif other.options then
        local offered = false
        for option = 1, #other.options do
          offered = offered or other.options[option] == when
        end
        if not offered then
          fail(group, 'field %s: %s does not offer %s', field.key, enabledBy, when)
        end
      end
      described.enabledBy, described.enabledWhen = enabledBy, when
      depends(described, enabledBy)
    elseif field.enabledWhen ~= nil then
      fail(group, 'field %s: enabledWhen needs enabledBy', field.key)
    end
    local dependsOn = described.dependsOn
    for position = 1, dependsOn and #dependsOn or 0 do
      local on = dependsOn[position]
      if not byKey[on] or on == field.key then
        fail(group, 'field %s: dependsOn must name other fields of the group', field.key)
      end
      depends(described, on)
    end
    if StoredType[described.kind] == 'number' then
      described.minFrom = limitSource(group, field, 'minFrom', byKey)
      described.maxFrom = limitSource(group, field, 'maxFrom', byKey)
      if described.minFrom then depends(described, described.minFrom.key) end
      if described.maxFrom then depends(described, described.maxFrom.key) end
    elseif field.minFrom ~= nil or field.maxFrom ~= nil then
      fail(group, 'field %s: only a number field takes minFrom or maxFrom', field.key)
    end
  end

  return {
    key = group,
    scope = scope,
    l10n = description.l10n,
    name = description.name,
    description = description.description,
    permanentStorage = description.permanentStorage ~= false,
    reset = description.reset,
    fields = list,
    byKey = byKey,
    dependents = dependents,
  }
end

---The limits a number field has now, given the values of the fields it leans on.
---@param field H3UI.SettingsFieldDescription
---@param read fun(key: string): any
---@return number min
---@return number max
local function limits(field, read)
  local min, max = field.min, field.max
  local minFrom, maxFrom = field.minFrom, field.maxFrom
  if minFrom then
    local other = read(minFrom.key)
    if Type(other) == 'number' and other + minFrom.offset > min then
      min = other + minFrom.offset
    end
  end
  if maxFrom then
    local other = read(maxFrom.key)
    if Type(other) == 'number' and other + maxFrom.offset < max then
      max = other + maxFrom.offset
    end
  end

  return min, max
end

---What a stored value is read as: itself when it is valid, the nearest valid number for one
---outside its limits, and the default for anything else. A stored value an update has made
---invalid is so shown rightly without being written over.
---@param field H3UI.SettingsFieldDescription
---@param value any
---@param read fun(key: string): any
---@return any
local function valid(field, value, read)
  if Unchecked[field.kind] then
    if value ~= nil and field.get then value = field.get(value) end
    if value == nil then return field.default end
    return value
  end

  if Type(value) ~= StoredType[field.kind] then return field.default end

  if Type(value) == 'number' then
    if value ~= value then return field.default end
    local min, max = limits(field, read)
    -- Two fields that lean on each other can leave no room between them; the lower limit holds.
    if max < min then max = min end
    if value < min then value = min end
    if value > max then value = max end
    if field.integer then value = MathFloor(value + 0.5) end

    return value
  end

  if field.kind == 'selector' then
    local options = field.options --[[@as string[] ]]
    for index = 1, #options do
      if options[index] == value then return value end
    end

    return field.default
  end

  return value
end

---Whether a field can be changed now.
---@param field H3UI.SettingsFieldDescription
---@param read fun(key: string): any
---@return boolean
local function enabled(field, read)
  if not field.enabledBy then return true end

  return read(field.enabledBy) == field.enabledWhen
end

---The same group as the engine's settings interface registers it, so the defaults and the
---storage lifetime have one source and the engine's own page can draw the group.
---@param description H3UI.SettingsGroupDescription
---@param page string The key of the engine settings page the group belongs to.
---@param order? number
---@return table
local function engineGroup(description, page, order)
  local settings = {}
  for index = 1, #description.fields do
    local field = description.fields[index]
    local renderer = EngineRenderer[field.kind] or field.renderer
    local argument = field.argument
    if StoredType[field.kind] == 'number' then
      argument = { integer = field.integer }
      if field.min ~= -MathHuge then argument.min = field.min end
      if field.max ~= MathHuge then argument.max = field.max end
    elseif field.kind == 'selector' then
      argument = { l10n = description.l10n, items = field.options }
    end
    -- A header, or a field that stores nothing, is no setting of the engine's.
    if renderer and field.default ~= nil then
      settings[#settings + 1] = {
        key = field.key,
        renderer = renderer,
        name = field.name,
        description = field.description,
        default = field.default,
        argument = argument,
      }
    end
  end

  return {
    key = description.key,
    page = page,
    order = order,
    l10n = description.l10n,
    name = description.name,
    description = description.description,
    permanentStorage = description.permanentStorage,
    settings = settings,
  }
end

-- Lets a caller tell a checked description from the table it was made from.
---@param value any
---@return boolean
local function isDescribed(value)
  return Type(value) == 'table'
    and Type(value.byKey) == 'table'
    and Type(value.dependents) == 'table'
end

return {
  describe = describe,
  enabled = enabled,
  engineGroup = engineGroup,
  isDescribed = isDescribed,
  limits = limits,
  valid = valid,
}
