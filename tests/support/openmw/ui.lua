---@omw-context none

---@module 'support.openmw.ui'

local userdata = require 'support.openmw.userdata'
local util = require 'support.openmw.util'

local Error, IPairs, RawGet, RawSet, SetMetatable, StrFormat, TableRemove, ToString, Type =
  error, ipairs, rawget, rawset, setmetatable, string.format, table.remove, tostring, type

---@type OpenMWStandIn.UserdataType
local TextureType = {
  names = { luau = 'openmw.ui.TextureResource', luajit = 'LuaUi::TextureResource' },
  -- The engine does not say what a texture was made from.
  get = function() end,
}

local ElementMethods = {}

---@type OpenMWStandIn.UserdataType
local ElementType = {
  names = { luau = 'openmw.ui.Element', luajit = 'LuaUi::Element' },
  get = function(payload, key)
    if key == 'layout' then return payload.layout, true end
    -- Reading a name off an Element is how the engine's own content looks for one.
    if key == 'name' then return nil, true end
    return ElementMethods[key]
  end,
  set = function(payload, key, value)
    if key ~= 'layout' or Type(value) ~= 'table' then return false end
    payload.layout = value
    return true
  end,
}

local function isElement(value) return userdata.is(value, ElementType) end

-- The engine's components/lua_ui/content.lua.
local Content = {}

local function checkChild(value)
  if Type(value) ~= 'table' and not isElement(value) then
    Error('Content can only contain tables and Elements', 3)
  end
end

local function childName(value)
  local name = value and value.name
  return Type(name) == 'string' and name or nil
end

local function reindex(content)
  local names = {}
  for index = 1, #content do
    local name = childName(RawGet(content, index))
    if name then names[name] = index end
  end
  RawSet(content, '__nameIndex', names)
end

local ContentMethods = {
  insert = function(self, index, value)
    if Type(index) ~= 'number' then
      Error(StrFormat('Unexpected Content key: %s', ToString(index)), 2)
    end
    if index < 1 or index > #self + 1 then
      Error(StrFormat('Invalid Content index: %s', ToString(index)), 2)
    end
    checkChild(value)
    for position = #self, index, -1 do
      RawSet(self, position + 1, RawGet(self, position))
    end
    RawSet(self, index, value)
    reindex(self)
  end,
  indexOf = function(self, value)
    if Type(value) == 'string' then return RawGet(self, '__nameIndex')[value] end
    for index = 1, #self do
      if RawGet(self, index) == value then return index end
    end
  end,
  add = function(self, value)
    self:insert(#self + 1, value)
    return #self
  end,
}

local function contentIndex(content, key)
  if Type(key) == 'string' then return RawGet(content, '__nameIndex')[key] end
  return key
end

Content.__index = function(self, key)
  if ContentMethods[key] then return ContentMethods[key] end
  local index = contentIndex(self, key)
  return index and RawGet(self, index)
end
Content.__newindex = function(self, key, value)
  local index = contentIndex(self, key)
  if Type(index) ~= 'number' or index < 1 or index > #self + (value == nil and 0 or 1) then
    Error(StrFormat('Invalid Content index: %s', ToString(key)), 2)
  end
  if value == nil then
    TableRemove(self, index)
  else
    checkChild(value)
    RawSet(self, index, value)
  end
  reindex(self)
end
Content.__tostring = function(self) return StrFormat('UiContent{%d layouts}', #self) end
Content.__metatable = false

local function content(source)
  local result = {}
  for index, value in IPairs(source) do
    checkChild(value)
    result[index] = value
  end
  reindex(result)

  return SetMetatable(result, Content)
end

---@class OpenMWStandIn.UiOptions
---@field layers? { name: string, size: openmw.util.Vector2 }[]
---@field screenSize? openmw.util.Vector2

---@param options? OpenMWStandIn.UiOptions
---@return table ui
---@return { created: table[], destroyed: table<table, boolean>, elements: table[], messages: string[], pages: table[], updates: table } record What was done with it.
local function newUi(options)
  options = options or {}
  local screenSize = options.screenSize or util.vector2(1920, 1080)
  local record =
    { created = {}, destroyed = {}, elements = {}, messages = {}, pages = {}, updates = {} }

  local layers = options.layers
  if not layers then
    layers = {}
    for index, name in IPairs {
      'Scene',
      'HUD',
      'Windows',
      'Modal',
      'MainMenu',
      'Notification',
      'Popup',
    } do
      layers[index] = { name = name, size = screenSize }
    end
  end
  SetMetatable(layers, {
    __index = {
      indexOf = function(name)
        for index = 1, #layers do
          if layers[index].name == name then return index end
        end
      end,
    },
  })

  ElementMethods.update = function(element)
    record.updates[element] = (record.updates[element] or 0) + 1
  end
  ElementMethods.destroy = function(element)
    record.destroyed[element] = true
    for index = 1, #record.elements do
      if record.elements[index] == element then
        TableRemove(record.elements, index)
        return
      end
    end
  end

  return userdata.package('openmw.ui', {
    ALIGNMENT = userdata.package('openmw.ui.ALIGNMENT', { Start = 0, Center = 1, End = 2 }),
    TYPE = userdata.package('openmw.ui.TYPE', {
      Container = 'LuaContainer',
      Flex = 'LuaFlex',
      Image = 'LuaImage',
      Text = 'LuaText',
      TextEdit = 'LuaTextEdit',
      Widget = 'LuaWidget',
      Window = 'LuaWindow',
    }),
    content = content,
    create = function(layout)
      if Type(layout) ~= 'table' then Error('ui.create expects a layout', 2) end
      local element = userdata.create(ElementType, { layout = layout })
      record.created[#record.created + 1] = element
      record.elements[#record.elements + 1] = element
      return element
    end,
    layers = layers,
    registerSettingsPage = function(page) record.pages[#record.pages + 1] = page end,
    removeSettingsPage = function(page)
      for index = 1, #record.pages do
        if record.pages[index] == page then
          TableRemove(record.pages, index)
          return
        end
      end
    end,
    screenSize = function() return screenSize end,
    showMessage = function(message) record.messages[#record.messages + 1] = message end,
    texture = function(description)
      if
        Type(description) ~= 'table'
        or Type(description.path) ~= 'string'
        or description.path == ''
      then
        Error('Invalid texture path', 2)
      end
      return userdata.create(TextureType, {
        offset = description.offset,
        path = description.path,
        size = description.size,
      })
    end,
  }),
    record
end

return newUi
