---@omw-context none

---The resolved layouts kept in tests/golden, one line of JSON in each file.
---@module 'support.golden'

local StrFormat, StrMatch = string.format, string.match

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/support/golden%.lua$' or '.'

---@param theme string
---@param name string
---@return string
local function path(theme, name) return StrFormat('tests/golden/%s/%s.json', theme, name) end

---@param theme string
---@param name string
---@return string?
local function read(theme, name)
  -- A Luau bundle has no files, and brings these along.
  if not io then return require('support.goldenFiles')[path(theme, name)] end

  local file = io.open(StrFormat('%s/%s', root, path(theme, name)), 'rb')
  if not file then return nil end
  local contents = file:read '*a'
  file:close()

  return StrMatch(contents, '^(.-)\n?$')
end

return { path = path, read = read, root = root }
