---@omw-context none

-- Writes H3UI layouts in the resolved layout format, with no game running. It runs H3UI's own Lua,
-- so it needs a runtime the game has.
--
-- Usage, from LuaJIT:
--   luajit tests/support/exportLayout.lua <fixture> <theme>   one layout, on standard output
--   luajit tests/support/exportLayout.lua --list              the fixtures and the themes
--   luajit tests/support/exportLayout.lua --golden            rewrite tests/golden, and say what changed

local Error, IOOpen, IOWrite, Next, StrFormat, TableConcat, TableSort, ToString, Type =
  error, io.open, io.write, next, string.format, table.concat, table.sort, tostring, type

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/support/exportLayout%.lua$' or '.'

package.path =
  StrFormat('%s/content/h3lp_yours3lf/?.lua;%s/tests/?.lua;%s', root, root, package.path)

local decode = require 'support.json'
local fixtures = require 'support.layoutFixtures'
local golden = require 'support.golden'

-- Files named in the summary before it only counts them.
local ShownNodes = 5

---@param left any
---@param right any
---@return boolean
local function same(left, right)
  if Type(left) ~= 'table' or Type(right) ~= 'table' then return left == right end
  for key, value in Next, left do
    if not same(value, right[key]) then return false end
  end
  for key in Next, right do
    if left[key] == nil then return false end
  end

  return true
end

---The paths of the nodes that differ, children apart from their parents.
---@param before table?
---@param after table?
---@param path string
---@param changed string[]
local function compareNodes(before, after, path, changed)
  if not before or not after then
    changed[#changed + 1] =
      StrFormat('%s %s', path == '' and '/' or path, after and 'added' or 'removed')
    return
  end

  local fields, differing = {}, {}
  for key in Next, before do
    fields[key] = true
  end
  for key in Next, after do
    fields[key] = true
  end
  fields.content, fields.template = nil, nil
  for key in Next, fields do
    if not same(before[key], after[key]) then differing[#differing + 1] = key end
  end
  if #differing > 0 then
    TableSort(differing)
    changed[#changed + 1] =
      StrFormat('%s %s', path == '' and '/' or path, TableConcat(differing, ', '))
  end

  for _, field in Next, { 'template', 'content' } do
    local old, new = before[field] or {}, after[field] or {}
    for index = 1, #old > #new and #old or #new do
      compareNodes(old[index], new[index], StrFormat('%s/%s/%d', path, field, index - 1), changed)
    end
  end
end

-- A resource is an index into the texture table, which moves when a texture is added before it.
---@param document table
local function nameTextures(document)
  local function visit(node)
    local resource = node.props and node.props.resource
    if resource then node.props.resource = document.textures[resource + 1] end
    for _, field in Next, { 'template', 'content' } do
      for index = 1, #(node[field] or {}) do
        visit(node[field][index])
      end
    end
  end
  visit(document.root)
end

---@param previous string?
---@param current string
---@return string
local function summary(previous, current)
  if not previous then return 'new' end

  local before, after, changed = decode(previous), decode(current), {}
  nameTextures(before)
  nameTextures(after)
  compareNodes(before.root, after.root, '', changed)
  if not same(before.conditions, after.conditions) then changed[#changed + 1] = 'the conditions' end

  local lines = { StrFormat('%d nodes changed', #changed) }
  for index = 1, #changed < ShownNodes and #changed or ShownNodes do
    lines[#lines + 1] = StrFormat('  %s', changed[index])
  end
  if #changed > ShownNodes then
    lines[#lines + 1] = StrFormat('  and %d more', #changed - ShownNodes)
  end

  return TableConcat(lines, '\n')
end

local function writeGoldens()
  local written = 0
  for _, theme in Next, fixtures.themes do
    local export = fixtures.start(theme)
    for _, name in Next, fixtures.names do
      local previous, current = golden.read(theme, name), export(name)
      if previous ~= current then
        local path = golden.path(theme, name)
        local file, problem = IOOpen(StrFormat('%s/%s', root, path), 'wb')
        if not file then Error(StrFormat('cannot write %s: %s', path, ToString(problem)), 0) end
        ---@cast file file*
        file:write(current, '\n')
        file:close()
        written = written + 1
        IOWrite(path, ': ', summary(previous, current), '\n')
      end
    end
  end
  IOWrite(StrFormat('%d files written\n', written))
end

local first, theme = arg[1], arg[2]
if first == '--golden' then
  writeGoldens()
elseif first == '--list' then
  IOWrite('fixtures: ', TableConcat(fixtures.names, ' '), '\n')
  IOWrite('themes: ', TableConcat(fixtures.themes, ' '), '\n')
elseif first and theme then
  IOWrite(fixtures.start(theme)(first), '\n')
else
  Error('usage: luajit tests/support/exportLayout.lua <fixture> <theme> | --list | --golden', 0)
end
