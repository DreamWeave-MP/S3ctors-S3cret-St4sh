---@omw-context none

---Stands in for core.l10n, with the messages the mod ships. Asking for a message there is none of, or
---leaving out what one is filled in with, is an error here; in the game the player would see it.

local Error, StrFormat, StrSub, ToNumber, ToString =
  error, string.format, string.sub, tonumber, tostring

local Path = 'content/s3maphore/00 Core/l10n/S3maphorePlaylists/en.yaml'

---@return string
local function readMessages()
  -- A Luau bundle has no files, and brings the messages along.
  if not io then return require 'support.messages' end

  local source = debug.getinfo(1, 'S').source
  local root = source:match '^@(.+)/tests/support/l10n%.lua$' or '.'
  local file = assert(io.open(StrFormat('%s/%s', root, Path), 'rb'))
  local contents = file:read '*a'
  file:close()
  return contents
end

local Messages = {}
for line in readMessages():gmatch '[^\n]+' do
  local key, value = line:match '^([%w_]+): "(.*)"$'
  if key then
    assert(not Messages[key], StrFormat('%s is there twice', key))
    Messages[key] = value:gsub('\\(.)', '%1')
  else
    assert(line:sub(1, 1) == '#', StrFormat('not a message: %s', line))
  end
end

---Where the brace that opens at a position closes.
---@param text string
---@param start integer
---@return integer
local function closing(text, start)
  local depth = 0
  for index = start, #text do
    local character = StrSub(text, index, index)
    if character == '{' then depth = depth + 1 end
    if character == '}' then depth = depth - 1 end
    if depth == 0 then return index end
  end
  error(StrFormat('a brace is left open in %s', text))
end

---@param text string
---@param values table<string, any>
---@return string
local function format(text, values)
  local parts, position = {}, 1
  while true do
    local start = text:find('{', position, true)
    if not start then break end

    parts[#parts + 1] = StrSub(text, position, start - 1)
    local finish = closing(text, start)
    local inside = StrSub(text, start + 1, finish - 1)
    local name, forms = inside:match '^([%w_]+), plural, (.+)$'
    name = name or inside:match '^[%w_]+$'
    local value = values[name]
    if value == nil then Error(StrFormat('"%s" needs %s', text, ToString(name or inside)), 0) end

    if forms then
      local chosen, at = nil, 1
      local wanted = { [StrFormat('=%s', ToString(value))] = 3, one = value == 1 and 2, other = 1 }
      local best = 0
      while at <= #forms do
        local selector, open = forms:match('^%s*([=%w]+)%s*(){', at)
        if not selector then break end
        local close = closing(forms, open)
        if (wanted[selector] or 0) > best then
          best, chosen = wanted[selector], StrSub(forms, open + 1, close - 1)
        end
        at = close + 1
      end
      assert(ToNumber(value), StrFormat('"%s" counts %s', text, ToString(value)))
      parts[#parts + 1] = format(assert(chosen, text), values):gsub('#', ToString(value))
    else
      parts[#parts + 1] = ToString(value)
    end
    position = finish + 1
  end

  parts[#parts + 1] = StrSub(text, position)
  return table.concat(parts)
end

local L10n = { messages = Messages }

---@param context string
---@return fun(key: string, values?: table<string, any>): string
function L10n.l10n(context)
  if context ~= 'S3maphorePlaylists' then
    return function(key) return key end
  end
  return function(key, values)
    local message = Messages[key]
    if not message then Error(StrFormat('there is no message %s', ToString(key)), 2) end
    return format(message, values or {})
  end
end

return L10n
