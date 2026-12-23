---@omw-context none

---Checks a resolved layout document, such as one another program wrote or changed, against
---docs/concepts/resolved-layout.md. The first mistake raises, naming where it is.
---@module 'scripts.h3.layout.validate'

local vocabulary = require 'scripts.h3.layout.vocabulary'

local Error, MathFloor, MathHuge, Next, StrFormat, TableSort, ToString, Type =
  error, math.floor, math.huge, next, string.format, table.sort, tostring, type

local Alignments = {}
for index = 1, #vocabulary.alignments do
  Alignments[vocabulary.alignments[index]] = true
end

local DocumentKeys =
  { conditions = true, h3ui_layout = true, root = true, textures = true, theme = true }
local ConditionKeys = { screen = true, textSize = true, transparency = true }
local TextSizeKeys = { header = true, normal = true }
local TransparencyKeys = { chrome = true, menu = true }
local TextureKeys = { offset = true, path = true, size = true }
local NodeKeys = {
  content = true,
  element = true,
  external = true,
  interactive = true,
  layer = true,
  name = true,
  props = true,
  template = true,
  type = true,
}

---@param path string
---@param message string
---@param ... any
local function fail(path, message, ...)
  Error(StrFormat('H3 UI layout %s: %s', path == '' and '/' or path, StrFormat(message, ...)), 0)
end

---@param value any
---@return boolean
local function isFinite(value)
  return Type(value) == 'number' and value == value and value ~= MathHuge and value ~= -MathHuge
end

---The keys of a table in order, so that the same document always raises the same mistake.
---@param value any
---@param path string
---@return string[]
local function sortedKeys(value, path)
  if Type(value) ~= 'table' then fail(path, 'expected a table, got %s', Type(value)) end
  local keys = {}
  for key in Next, value do
    if Type(key) ~= 'string' then fail(path, 'unexpected key %s', ToString(key)) end
    keys[#keys + 1] = key
  end
  TableSort(keys)

  return keys
end

---@param value any
---@param known table<string, any>
---@param path string
---@return string[]
local function knownKeys(value, known, path)
  local keys = sortedKeys(value, path)
  for index = 1, #keys do
    if not known[keys[index]] then fail(path, 'unknown field %s', keys[index]) end
  end

  return keys
end

---@param value any
---@param path string
---@return integer count
local function list(value, path)
  if Type(value) ~= 'table' then fail(path, 'expected a list, got %s', Type(value)) end
  local count = 0
  for key in Next, value do
    if Type(key) ~= 'number' then fail(path, 'expected a list, found the key %s', ToString(key)) end
    count = count + 1
  end
  if count ~= #value then fail(path, 'the list has a gap') end

  return count
end

---@param value any
---@param count integer
---@param path string
---@param low? number
---@param high? number
local function numbers(value, count, path, low, high)
  if list(value, path) ~= count then fail(path, 'expected %d numbers', count) end
  for index = 1, count do
    local item = value[index]
    if not isFinite(item) then fail(path, 'expected %d finite numbers', count) end
    if low and item < low or high and item > high then
      fail(path, 'expected numbers from %g to %g', low, high)
    end
  end
end

---@param value any
---@param keys table<string, boolean>
---@param path string
local function numberFields(value, keys, path)
  knownKeys(value, keys, path)
  for key in Next, keys do
    if not isFinite(value[key]) then fail(path, '%s must be a finite number', key) end
  end
end

---@type table<H3UI.LayoutValueKind, fun(value: any, path: string, document: table, used: table<integer, boolean>)>
local ValueChecks = {
  alignment = function(value, path)
    if not Alignments[value] then fail(path, 'unknown alignment %s', ToString(value)) end
  end,
  boolean = function(value, path)
    if Type(value) ~= 'boolean' then fail(path, 'expected a boolean, got %s', Type(value)) end
  end,
  color = function(value, path) numbers(value, 4, path, 0, 1) end,
  number = function(value, path)
    if not isFinite(value) then fail(path, 'expected a finite number, got %s', ToString(value)) end
  end,
  string = function(value, path)
    if Type(value) ~= 'string' then fail(path, 'expected a string, got %s', Type(value)) end
  end,
  texture = function(value, path, document, used)
    if not isFinite(value) or value ~= MathFloor(value) or not document.textures[value + 1] then
      fail(path, 'there is no texture %s', ToString(value))
    end
    used[value] = true
  end,
  vector2 = function(value, path) numbers(value, 2, path) end,
  vector4 = function(value, path) numbers(value, 4, path) end,
}

---@param document table
---@param used table<integer, boolean>
---@param node any
---@param path string
---@param isRoot boolean
---@param active table<table, boolean>
local function checkNode(document, used, node, path, isRoot, active)
  knownKeys(node, NodeKeys, path)
  if active[node] then fail(path, 'this layout contains itself') end
  active[node] = true

  local known = vocabulary.props[node.type]
  if not known then fail(path, 'unknown widget type %s', ToString(node.type)) end
  if node.name ~= nil and Type(node.name) ~= 'string' then fail(path, 'a name must be a string') end
  if node.layer ~= nil then
    if not isRoot then fail(path, 'only the root is on a layer') end
    if Type(node.layer) ~= 'string' then fail(path, 'a layer must be a string') end
  end
  if node.element ~= nil and (isRoot or node.element ~= true) then
    fail(path, 'element is true or left out, and left out of the root')
  end

  ---@param what 'props'|'external'
  ---@param kinds table<string, H3UI.LayoutValueKind>
  local function checkValues(what, kinds)
    local values = node[what]
    if values == nil then return end
    local valuesPath = StrFormat('%s/%s', path, what)
    local keys = knownKeys(values, kinds, valuesPath)
    if #keys == 0 then fail(valuesPath, 'a field with nothing in it is left out') end
    for index = 1, #keys do
      local key = keys[index]
      ValueChecks[kinds[key]](values[key], StrFormat('%s/%s', valuesPath, key), document, used)
    end
  end
  checkValues('props', known)
  checkValues('external', vocabulary.external)

  if node.interactive ~= nil then
    local eventsPath = StrFormat('%s/interactive', path)
    local count = list(node.interactive, eventsPath)
    if count == 0 then fail(eventsPath, 'a field with nothing in it is left out') end
    for index = 1, count do
      local event = node.interactive[index]
      if not vocabulary.hears(node.type, event) then
        fail(eventsPath, 'a %s hears no event %s', node.type, ToString(event))
      end
      if index > 1 and node.interactive[index - 1] >= event then
        fail(eventsPath, 'events are sorted, and each is listed once')
      end
    end
  end

  ---@param field 'template'|'content'
  local function checkChildren(field)
    local children = node[field]
    if children == nil then return end
    local childrenPath = StrFormat('%s/%s', path, field)
    local count = list(children, childrenPath)
    if count == 0 then fail(childrenPath, 'a field with nothing in it is left out') end
    for index = 1, count do
      local childPath = StrFormat('%s/%d', childrenPath, index - 1)
      checkNode(document, used, children[index], childPath, false, active)
    end
  end
  checkChildren 'template'
  checkChildren 'content'

  active[node] = nil
end

---@param document any
---@return H3UI.LayoutDocument
local function validate(document)
  if Type(document) ~= 'table' then fail('', 'expected a document, got %s', Type(document)) end
  if document.h3ui_layout ~= vocabulary.VERSION then
    Error(StrFormat('Unsupported H3 UI layout version: %s', ToString(document.h3ui_layout)), 0)
  end
  knownKeys(document, DocumentKeys, 'document')
  if Type(document.theme) ~= 'string' or document.theme == '' then
    fail('document/theme', 'expected the id of a theme')
  end

  local conditions = document.conditions
  knownKeys(conditions, ConditionKeys, 'document/conditions')
  numbers(conditions.screen, 2, 'document/conditions/screen')
  numberFields(conditions.textSize, TextSizeKeys, 'document/conditions/textSize')
  numberFields(conditions.transparency, TransparencyKeys, 'document/conditions/transparency')

  local textureCount, seen = list(document.textures, 'document/textures'), {}
  for index = 1, textureCount do
    local texture, path = document.textures[index], StrFormat('document/textures/%d', index - 1)
    knownKeys(texture, TextureKeys, path)
    if Type(texture.path) ~= 'string' or texture.path == '' then
      fail(path, 'expected the path of an image')
    end
    numbers(texture.offset, 2, path)
    numbers(texture.size, 2, path)

    local key = StrFormat(
      '%.9g %.9g %.9g %.9g %s',
      texture.offset[1],
      texture.offset[2],
      texture.size[1],
      texture.size[2],
      texture.path
    )
    if seen[key] then fail(path, 'this texture is listed twice') end
    seen[key] = true
  end

  local used = {}
  checkNode(document, used, document.root, '', true, {})
  for index = 0, textureCount - 1 do
    if not used[index] then
      fail(StrFormat('document/textures/%d', index), 'nothing uses this texture')
    end
  end

  return document
end

return validate
