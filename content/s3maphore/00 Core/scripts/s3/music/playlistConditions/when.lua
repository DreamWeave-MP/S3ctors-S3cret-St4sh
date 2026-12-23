---@module 'doc.s3maphoreTypes'
---@omw-context player

---How a playlist file says when a playlist plays:
---
---condition = When.all {
---  When.isInCombat(false),
---  When.region { 'bitter coast region', 'west gash region' },
---}
---
---There is one for every rule, which takes what the rule of that name takes, and one for every
---state. Unlike a function, a condition can be read and changed in the playlist window.

local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Tilesets = require 'doc.tilesets'

local StrFormat, TableSort, error, next, type = string.format, table.sort, error, next, type

local Registry = PlaylistConditions.registry

---@type table<string, 'eq'|'ne'|'lt'|'le'|'gt'|'ge'>
local Operators =
  { ['=='] = 'eq', ['~='] = 'ne', ['<'] = 'lt', ['<='] = 'le', ['>'] = 'gt', ['>='] = 'ge' }

---@type table<table, string>
local TilesetNames = {}
for name, tileset in next, Tilesets do
  TilesetNames[tileset] = name
end

---A list of names, whether it was written as one or as a table of names that are true.
---@param value any
---@return any
local function names(value)
  if type(value) ~= 'table' or value[1] ~= nil then return value end
  local result = {}
  for name, wanted in next, value do
    if wanted ~= true then
      error(StrFormat('"%s" must be true: use When.isNot for what must not match', name), 0)
    end
    result[#result + 1] = name
  end
  TableSort(result)
  return result
end

---The two ends of a range. A plain number is both.
---@param name any
---@param bounds any
---@return number? min
---@return number? max
local function rangeOf(name, bounds)
  if type(name) ~= 'string' then
    local listed = type(bounds) == 'string' and bounds or 'Name'
    error(StrFormat('Each name needs its number, such as { ["%s"] = 1 }', listed), 0)
  end
  if type(bounds) == 'number' then return bounds, bounds end
  if type(bounds) ~= 'table' then
    error(StrFormat('"%s" must be a number, or a table with min and max', name), 0)
  end
  for key, bound in next, bounds do
    if key ~= 'min' and key ~= 'max' then
      error(StrFormat('"%s" can have min and max, not "%s"', name, tostring(key)), 0)
    end
    if type(bound) ~= 'number' then
      error(StrFormat('The %s of "%s" must be a number', key, name), 0)
    end
  end

  local least, most = bounds.min, bounds.max
  if least and most and least > most then
    error(StrFormat('"%s" has a min that is above its max', name), 0)
  end
  return least, most
end

---@type table<string, fun(value: any): any>
local Readers = {
  level = function(value)
    if type(value) ~= 'table' then return value end
    local mode = value.absolute and 'absolute' or 'relative'
    local bounds = value[mode] or {}
    return { max = bounds.max, min = bounds.min, mode = mode }
  end,
  nameSet = names,
  objects = function(value)
    local tileset = TilesetNames[value]
    if tileset then return { tileset = tileset } end
    return names(value)
  end,
  patterns = function(value)
    if type(value) ~= 'table' then return value end
    return { allowed = value.allowed or {}, disallowed = value.disallowed or {} }
  end,
  ranges = function(value)
    if type(value) ~= 'table' then
      error('A table of names and numbers is needed, such as { Name = 1 }', 0)
    end
    local result = {}
    for name, bounds in next, value do
      local least, most = rangeOf(name, bounds)
      result[#result + 1] = { max = most, min = least, name = name }
    end
    TableSort(
      result,
      ---@param left { name: string }
      ---@param right { name: string }
      ---@return boolean
      function(left, right) return left.name < right.name end
    )
    return result
  end,
  services = names,
}

local When = {
  all = PlaylistConditions.all,
  any = PlaylistConditions.any,
  isNot = PlaylistConditions.not_,
}

for id, spec in next, Registry.rules do
  When[id] = function(...)
    local arguments = {}
    for index = 1, #spec.arguments do
      local value, read = (select(index, ...)), Readers[spec.arguments[index]]
      arguments[index] = read and read(value) or value
    end
    return PlaylistConditions.validate { args = arguments, id = id, kind = 'rule' }
  end
end

for id, spec in next, Registry.states do
  -- When.isInCombat(false), When.playlistTimeOfDay 'night', When.normalizedHealth('<', 0.5)
  When[id] = function(first, second)
    local operator, value = 'eq', first
    if second ~= nil then
      operator, value = Operators[first], second
      if not operator then
        error(StrFormat('%s cannot compare with "%s"', id, tostring(first)), 0)
      end
    end
    if value == nil and spec.valueType == 'boolean' then value = true end
    return PlaylistConditions.state(id, operator, value)
  end
end

return setmetatable(When, {
  __index = function(_, name)
    error(StrFormat('There is no condition named "%s"', tostring(name)), 2)
  end,
})
