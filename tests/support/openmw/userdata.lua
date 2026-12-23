---@omw-context none

---Engine objects for tests and tools: userdata that answers to its engine type name the way each
---runtime does, and refuses a key the object does not have.
---@module 'support.openmw.userdata'

local Error, GetMetatable, NewProxy, Next, SetMetatable, StrFormat, ToString, Type =
  error, getmetatable, newproxy, next, setmetatable, string.format, tostring, type

local IsLuau = _VERSION == 'Luau'

local TypeNames = SetMetatable({}, { __mode = 'k' })

-- Luau's typeof reads a metatable's __type only from userdata the engine tagged, never from
-- newproxy, so it is answered for here.
if IsLuau then
  local builtinTypeof = typeof
  typeof = function(value) return TypeNames[value] or builtinTypeof(value) end
end

---@class OpenMWStandIn.UserdataType
---@field names { luau: string, luajit: string }
---@field get fun(payload: table, key: any): any, boolean? The value, and whether a nil one is meant.
---@field set? fun(payload: table, key: any, value: any): boolean
---@field operators? table<string, function>

---@param kind OpenMWStandIn.UserdataType
---@param payload table
---@return any
local function create(kind, payload)
  local value = NewProxy(true)
  local metatable = GetMetatable(value)
  local name = IsLuau and kind.names.luau or kind.names.luajit

  TypeNames[value] = name
  -- Here and not in a weak table, which would keep every object whose payload leads back to it.
  metatable.standInPayload = payload

  metatable.__index = function(_, key)
    if key == '__type' and not IsLuau then return { name = name } end
    local result, known = kind.get(payload, key)
    if result == nil and not known then
      Error(StrFormat('%s has no member %s', name, ToString(key)), 2)
    end
    return result
  end
  metatable.__newindex = function(_, key, item)
    if not kind.set or not kind.set(payload, key, item) then
      Error(StrFormat('%s cannot be given a %s', name, ToString(key)), 2)
    end
  end
  if kind.operators then
    for operator, implementation in Next, kind.operators do
      metatable[operator] = implementation
    end
  end

  return value
end

---@param value any
---@return string?
local function typeName(value) return Type(value) == 'userdata' and TypeNames[value] or nil end

---What an object was made with.
---@param value any
---@return table?
local function payload(value) return TypeNames[value] and GetMetatable(value).standInPayload or nil end

---@param value any
---@param kind OpenMWStandIn.UserdataType
---@return boolean
local function is(value, kind)
  return typeName(value) == (IsLuau and kind.names.luau or kind.names.luajit)
end

---A package table that refuses what the stand-in does not have, instead of answering nil.
---@param name string
---@param members table
---@return table
local function package(name, members)
  return SetMetatable(members, {
    __index = function(_, key)
      Error(StrFormat('the stand-in for %s has no %s', name, ToString(key)), 2)
    end,
  })
end

return {
  create = create,
  is = is,
  package = package,
  payload = payload,
  typeName = typeName,
}
