---@omw-context none

---Reads JSON, for tests and tools that check what H3UI wrote. H3UI itself only writes it.
---@module 'support.json'

local Error, StrByte, StrChar, StrFind, StrFormat, StrMatch, StrSub, TableConcat, ToNumber =
  error,
  string.byte,
  string.char,
  string.find,
  string.format,
  string.match,
  string.sub,
  table.concat,
  tonumber

local Escapes = {
  ['"'] = '"',
  ['/'] = '/',
  ['\\'] = '\\',
  b = '\b',
  f = '\f',
  n = '\n',
  r = '\r',
  t = '\t',
}

---@param text string
---@return any
local function decode(text)
  local position = 1

  local function fail(expected)
    Error(StrFormat('expected %s at byte %d of the JSON', expected, position), 0)
  end

  local function skipSpace()
    position = StrMatch(text, '^[ \t\r\n]*()', position) --[[@as integer]]
  end

  local function readString()
    local parts = {}
    position = position + 1
    while true do
      local stop = StrFind(text, '["\\]', position) or fail 'the end of a string'
      parts[#parts + 1] = StrSub(text, position, stop - 1)
      if StrByte(text, stop) == 34 then
        position = stop + 1
        return TableConcat(parts)
      end

      local character = StrSub(text, stop + 1, stop + 1)
      if character == 'u' then
        -- H3UI escapes control characters this way and writes everything else as it is.
        local code = ToNumber(StrSub(text, stop + 2, stop + 5), 16)
        if not code or code > 127 then fail 'an escaped control character' end
        parts[#parts + 1] = StrChar(code --[[@as integer]])
        position = stop + 6
      else
        parts[#parts + 1] = Escapes[character] or fail 'an escaped character'
        position = stop + 2
      end
    end
  end

  local readValue

  local function readList()
    local list = {}
    position = position + 1
    skipSpace()
    if StrSub(text, position, position) == ']' then
      position = position + 1
      return list
    end
    while true do
      list[#list + 1] = readValue()
      local separator = StrSub(text, position, position)
      position = position + 1
      if separator == ']' then return list end
      if separator ~= ',' then fail 'a comma or the end of a list' end
    end
  end

  local function readObject()
    local object = {}
    position = position + 1
    skipSpace()
    if StrSub(text, position, position) == '}' then
      position = position + 1
      return object
    end
    while true do
      skipSpace()
      if StrSub(text, position, position) ~= '"' then fail 'a key' end
      local key = readString()
      skipSpace()
      if StrSub(text, position, position) ~= ':' then fail 'a colon' end
      position = position + 1
      object[key] = readValue()
      local separator = StrSub(text, position, position)
      position = position + 1
      if separator == '}' then return object end
      if separator ~= ',' then fail 'a comma or the end of an object' end
    end
  end

  readValue = function()
    skipSpace()
    local first, value = StrSub(text, position, position), nil
    if first == '{' then
      value = readObject()
    elseif first == '[' then
      value = readList()
    elseif first == '"' then
      value = readString()
    elseif StrSub(text, position, position + 3) == 'true' then
      value, position = true, position + 4
    elseif StrSub(text, position, position + 4) == 'false' then
      value, position = false, position + 5
    else
      local number = StrMatch(text, '^-?%d+%.?%d*[eE]?[+-]?%d*', position)
      value = number and ToNumber(number) or fail 'a value'
      position = position + #number
    end
    skipSpace()
    return value
  end

  local result = readValue()
  if position <= #text then fail 'the end' end

  return result
end

return decode
