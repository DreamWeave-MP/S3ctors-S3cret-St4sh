---@omw-context menu|player

---Writes a layout H3UI has resolved as plain data: the resolved layout format, described in
---docs/concepts/resolved-layout.md.
---@module 'scripts.h3.layout.export'

local ui = require 'openmw.ui'

local Runtime = require 'scripts.h3.runtime'
local textures = require 'scripts.h3.ui.textures'
local vocabulary = require 'scripts.h3.layout.vocabulary'

local Error, MathHuge, Next, StrFormat, TableSort, ToString, Type =
  error, math.huge, next, string.format, table.sort, tostring, type

local UserdataType, UserdataTypeName = Runtime.userdataType, Runtime.userdataTypeName

local LayoutKeys = {
  content = true,
  events = true,
  external = true,
  layer = true,
  name = true,
  props = true,
  template = true,
  type = true,
  userData = true,
}
local TemplateKeys = { content = true, props = true, type = true }

-- The format's names for the engine's own values.
local TypeNames, AlignmentNames = {}, {}
for name in Next, vocabulary.props do
  TypeNames[ui.TYPE[name]] = name
end
for index = 1, #vocabulary.alignments do
  local name = vocabulary.alignments[index]
  AlignmentNames[ui.ALIGNMENT[name]] = name
end

---@param path string
---@param message string
---@param ... any
---@return any
local function fail(path, message, ...)
  Error(StrFormat('H3 UI layout %s: %s', path == '' and '/' or path, StrFormat(message, ...)), 0)
end

---@param source table
---@return string[]
local function sortedKeys(source)
  local keys = {}
  for key in Next, source do
    keys[#keys + 1] = key
  end
  TableSort(keys)

  return keys
end

---@param value any
---@param path string
---@return number
local function finite(value, path)
  if Type(value) ~= 'number' or value ~= value or value == MathHuge or value == -MathHuge then
    fail(path, 'expected a finite number, got %s', ToString(value))
  end

  return value
end

---@param value any
---@param expected string
---@param path string
---@return any
local function engineValue(value, expected, path)
  local found = Type(value) == 'userdata' and UserdataTypeName(value) or Type(value)
  if found ~= expected then fail(path, 'expected %s, got %s', expected, ToString(found)) end

  return value
end

---@param document H3UI.LayoutDocument
---@param index table<string, integer>
---@param value any
---@param path string
---@return integer
local function textureIndex(document, index, value, path)
  local source = Type(value) == 'userdata' and textures.source(value) or nil
  if not source then
    fail(path, 'this texture was not made with H3UI.texture, so what it was made from is unknown')
  end
  ---@cast source H3UI.TextureRegion

  local offset, size = source.offset, source.size
  local key = StrFormat('%.9g %.9g %.9g %.9g %s', offset.x, offset.y, size.x, size.y, source.path)
  if not index[key] then
    index[key] = #document.textures
    document.textures[#document.textures + 1] = {
      path = source.path,
      offset = { finite(offset.x, path), finite(offset.y, path) },
      size = { finite(size.x, path), finite(size.y, path) },
    }
  end

  return index[key]
end

---Write a resolved layout down.
---@param layout openmw.ui.LayoutOrElement
---@param theme string
---@param conditions H3UI.LayoutConditions
---@return H3UI.LayoutDocument
local function export(layout, theme, conditions)
  ---@type H3UI.LayoutDocument
  ---@diagnostic disable-next-line: missing-fields
  local document = {
    h3ui_layout = vocabulary.VERSION,
    theme = theme,
    conditions = conditions,
    textures = {},
  }
  local textureIndices, active = {}, {}

  ---@param kind H3UI.LayoutValueKind
  ---@param value any
  ---@param path string
  ---@return any
  local function encoded(kind, value, path)
    if kind == 'number' then return finite(value, path) end
    if kind == 'boolean' or kind == 'string' then
      if Type(value) ~= kind then fail(path, 'expected a %s, got %s', kind, Type(value)) end
      return value
    end
    if kind == 'alignment' then
      return AlignmentNames[value] or fail(path, 'unknown alignment %s', ToString(value))
    end
    if kind == 'texture' then return textureIndex(document, textureIndices, value, path) end
    if kind == 'vector2' then
      value = engineValue(value, UserdataType.Vector2, path)
      return { finite(value.x, path), finite(value.y, path) }
    end
    if kind == 'vector4' then
      value = engineValue(value, UserdataType.Vector4, path)
      return {
        finite(value.x, path),
        finite(value.y, path),
        finite(value.z, path),
        finite(value.w, path),
      }
    end

    value = engineValue(value, UserdataType.Color, path)
    return {
      finite(value.r, path),
      finite(value.g, path),
      finite(value.b, path),
      finite(value.a, path),
    }
  end

  ---@param source table
  ---@param known table<string, H3UI.LayoutValueKind>
  ---@param what string
  ---@param path string
  ---@return table?
  local function values(source, known, what, path)
    local result
    local keys = sortedKeys(source)
    for index = 1, #keys do
      local key = keys[index]
      if not known[key] then fail(path, 'the engine reads no %s %s here', what, ToString(key)) end
      result = result or {}
      result[key] = encoded(known[key], source[key], StrFormat('%s/%s/%s', path, what, key))
    end

    return result
  end

  ---@param source table
  ---@param known table<string, boolean>
  ---@param what string
  ---@param path string
  local function checkKeys(source, known, what, path)
    for key in Next, source do
      if not known[key] then fail(path, 'the engine reads no %s key %s', what, ToString(key)) end
    end
  end

  local node

  ---@param content any
  ---@param field 'content'|'template'
  ---@param path string
  ---@return H3UI.LayoutNode[]?
  local function nodes(content, field, path)
    if content == nil or #content == 0 then return nil end

    local result = {}
    for index = 1, #content do
      result[index] = node(content[index], StrFormat('%s/%s/%d', path, field, index - 1), false)
    end

    return result
  end

  ---@param value any
  ---@param path string
  ---@param isRoot boolean
  ---@return H3UI.LayoutNode
  node = function(value, path, isRoot)
    local isElement = Type(value) == 'userdata'
    local source = value
    if isElement then source = value.layout end
    if Type(source) ~= 'table' then fail(path, 'expected a layout, got %s', Type(source)) end
    if active[source] then fail(path, 'this layout contains itself') end
    active[source] = true
    checkKeys(source, LayoutKeys, 'layout', path)

    local template = source.template
    if template ~= nil then checkKeys(template, TemplateKeys, 'template', path) end

    local engineType = source.type
    if template and template.type ~= nil then
      if engineType ~= nil and engineType ~= template.type then
        fail(path, 'the layout and its template are of different types')
      end
      engineType = template.type
    end
    local typeName = engineType == nil and 'Widget' or TypeNames[engineType]
    if not typeName then fail(path, 'unknown widget type %s', ToString(engineType)) end

    local name = source.name
    if name ~= nil and Type(name) ~= 'string' then fail(path, 'a name must be a string') end

    local props = source.props or {}
    if template and template.props then
      local merged = {}
      for key, item in Next, template.props do
        merged[key] = item
      end
      for key, item in Next, props do
        merged[key] = item
      end
      props = merged
    end

    local interactive
    if source.events then
      interactive = sortedKeys(source.events)
      for index = 1, #interactive do
        if not vocabulary.hears(typeName, interactive[index]) then
          fail(path, 'a %s hears no event %s', typeName, ToString(interactive[index]))
        end
      end
      if #interactive == 0 then interactive = nil end
    end

    local result = {
      type = typeName,
      name = name,
      layer = isRoot and source.layer or nil,
      props = values(props, vocabulary.props[typeName], 'props', path),
      external = values(source.external or {}, vocabulary.external, 'external', path),
      interactive = interactive,
      element = isElement and not isRoot or nil,
      template = template and nodes(template.content, 'template', path),
      content = nodes(source.content, 'content', path),
    }
    active[source] = nil

    return result
  end

  document.root = node(layout, '', true)

  return document
end

return export
