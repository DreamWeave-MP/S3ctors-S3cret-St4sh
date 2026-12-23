---@omw-context none

---JSON for plain data, the same bytes on every runtime: sorted keys, no spacing, and numbers with
---the nine digits that give a 32-bit float back exactly. An empty table is a list.
---@module 'scripts.h3.layout.encode'

local Error, MathHuge, Next, StrByte, StrFormat, StrGsub, TableConcat, TableSort, ToString, Type =
  error,
  math.huge,
  next,
  string.byte,
  string.format,
  string.gsub,
  table.concat,
  table.sort,
  tostring,
  type

local Escapes = {
  ['"'] = '\\"',
  ['\\'] = '\\\\',
  ['\b'] = '\\b',
  ['\f'] = '\\f',
  ['\n'] = '\\n',
  ['\r'] = '\\r',
  ['\t'] = '\\t',
}

---@param character string
---@return string
local function escape(character)
  return Escapes[character] or StrFormat('\\u%04x', StrByte(character))
end

---@param value string
---@return string
local function quoted(value) return StrFormat('"%s"', (StrGsub(value, '[%c"\\]', escape))) end

---@param value any
---@param write fun(text: string)
---@param active table<table, boolean>
local function encodeValue(value, write, active)
  local kind = Type(value)
  if kind == 'string' then return write(quoted(value)) end
  if kind == 'boolean' then return write(value and 'true' or 'false') end
  if kind == 'number' then
    if value ~= value or value == MathHuge or value == -MathHuge then
      Error('H3 UI cannot write a number that is not finite', 0)
    end
    -- Adding zero takes the sign off a negative one.
    return write(StrFormat('%.9g', value + 0))
  end
  if kind ~= 'table' then Error(StrFormat('H3 UI cannot write a %s as data', kind), 0) end
  if active[value] then Error('H3 UI cannot write data that contains itself', 0) end
  active[value] = true

  local count = #value
  if count > 0 or Next(value) == nil then
    write '['
    for index = 1, count do
      if index > 1 then write ',' end
      encodeValue(value[index], write, active)
    end
    write ']'
  else
    local keys = {}
    for key in Next, value do
      if Type(key) ~= 'string' then
        Error(StrFormat('H3 UI cannot write the key %s as data', ToString(key)), 0)
      end
      keys[#keys + 1] = key
    end
    TableSort(keys)

    write '{'
    for index = 1, #keys do
      if index > 1 then write ',' end
      write(quoted(keys[index]))
      write ':'
      encodeValue(value[keys[index]], write, active)
    end
    write '}'
  end
  active[value] = nil
end

---@param value any
---@return string
local function encode(value)
  local parts = {}
  encodeValue(value, function(text) parts[#parts + 1] = text end, {})

  return TableConcat(parts)
end

return encode
