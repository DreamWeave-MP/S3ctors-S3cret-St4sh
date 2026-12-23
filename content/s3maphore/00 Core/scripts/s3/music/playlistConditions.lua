---@omw-context player
local ConditionRegistry = require 'scripts.s3.music.playlistConditions.registry'
local Preparers = require 'scripts.s3.music.playlistConditions.preparers'
local Tilesets = require 'doc.tilesets'
local PlaylistConditions = {
  registry = ConditionRegistry,
  VERSION = 1,
  MAX_DEPTH = 64,
  MAX_NODES = 2048,
}
local metatable = {}
-- A side of a map square. Outdoors, objects are known for one square in each direction.
local FarthestDistance = 8192
local operators = { eq = '==', ne = '~=', lt = '<', le = '<=', gt = '>', ge = '>=' }

local function fail(path, message) error('Playlist condition ' .. path .. ': ' .. message, 0) end

local function fields(value, allowed, path)
  if type(value) ~= 'table' then fail(path, 'expected table') end
  for k in pairs(value) do
    if not allowed[k] then fail(path, 'unexpected field ' .. tostring(k)) end
  end
end

local function array(value, path)
  if type(value) ~= 'table' then fail(path, 'expected array') end
  local count = 0
  for k in pairs(value) do
    if type(k) ~= 'number' or k < 1 or k % 1 ~= 0 then fail(path, 'invalid array key') end
    count = count + 1
  end
  if count > PlaylistConditions.MAX_NODES then fail(path, 'array too large') end
  for i = 1, count do
    if value[i] == nil then fail(path, 'sparse array') end
  end
  return count
end

local function literal(value, kind, path)
  if type(value) ~= kind then fail(path, 'expected ' .. kind) end
  if kind == 'number' and (value ~= value or math.abs(value) == math.huge) then
    fail(path, 'expected finite number')
  end
  if kind == 'string' and #value > 16384 then fail(path, 'string too long') end
  return value
end

local function list(value, path, lower)
  local result = {}
  for i = 1, array(value, path) do
    local s = literal(value[i], 'string', path .. '[' .. i .. ']')
    result[i] = lower and string.lower(s) or s
  end
  return result
end

---A range with either end left open, copied into a table that may hold more.
local function range(value, path, out)
  out.min = value.min ~= nil and literal(value.min, 'number', path .. '.min') or nil
  out.max = value.max ~= nil and literal(value.max, 'number', path .. '.max') or nil
  return out
end

local RangeFields = { min = true, max = true }

-- What each kind of argument has to look like, and a clean copy of it.
local structured = {
  count = function(value, path)
    fields(value, { type = true, min = true, max = true }, path)
    return range(value, path, { type = literal(value.type, 'string', path .. '.type') })
  end,
  distance = function(value, path)
    if literal(value, 'number', path) < 1 or value > FarthestDistance then
      fail(path, string.format('distance must be from 1 to %d', FarthestDistance))
    end
    return value
  end,
  grids = function(value, path)
    local result = {}
    for i = 1, array(value, path) do
      local cell, cellPath = value[i], path .. '[' .. i .. ']'
      fields(cell, { x = true, y = true }, cellPath)
      result[i] = {
        x = literal(cell.x, 'number', cellPath .. '.x'),
        y = literal(cell.y, 'number', cellPath .. '.y'),
      }
    end
    return result
  end,
  level = function(value, path)
    fields(value, { mode = true, min = true, max = true }, path)
    if value.mode ~= 'absolute' and value.mode ~= 'relative' then
      fail(path, 'mode must be absolute or relative')
    end
    return range(value, path, { mode = value.mode })
  end,
  objects = function(value, path)
    if type(value) ~= 'table' or value.tileset == nil then return list(value, path, true) end
    fields(value, { tileset = true }, path)
    if type(Tilesets[value.tileset]) ~= 'table' then
      fail(path, 'unknown tileset ' .. tostring(value.tileset))
    end
    return { tileset = value.tileset }
  end,
  people = function(value, path)
    if literal(value, 'number', path) < 1 or value % 1 ~= 0 then
      fail(path, 'people must be a whole number from 1')
    end
    return value
  end,
  ranges = function(value, path)
    local result = {}
    for i = 1, array(value, path) do
      local entry, entryPath = value[i], path .. '[' .. i .. ']'
      fields(entry, { name = true, min = true, max = true }, entryPath)
      local name = string.lower(literal(entry.name, 'string', entryPath .. '.name'))
      result[i] = range(entry, entryPath, { name = name })
    end
    return result
  end,
  share = function(value, path)
    if literal(value, 'number', path) <= 0 or value > 1 then
      fail(path, 'share must be more than 0 and at most 1, such as 0.5 for half')
    end
    return value
  end,
  stats = function(value, path)
    fields(value, { health = true, magicka = true, fatigue = true }, path)
    local result = {}
    for name, bounds in pairs(value) do
      fields(bounds, RangeFields, path .. '.' .. name)
      result[name] = range(bounds, path .. '.' .. name, {})
    end
    return result
  end,
}

local function argument(value, kind, path)
  if structured[kind] then return structured[kind](value, path) end
  if kind == 'hour' then
    literal(value, 'number', path)
    if value < 0 or value > 24 or value % 1 ~= 0 then
      fail(path, 'hour must be an integer from 0 to 24')
    end
    return value
  elseif kind == 'patterns' then
    fields(value, { allowed = true, disallowed = true }, path)
    return {
      allowed = list(value.allowed, path .. '.allowed', true),
      disallowed = list(value.disallowed, path .. '.disallowed', true),
    }
  end
  if kind == 'nameSet' or kind == 'stringList' or kind == 'lowerList' or kind == 'services' then
    return list(value, path, kind == 'nameSet' or kind == 'lowerList')
  end
  fail(path, 'unknown argument kind ' .. tostring(kind))
end

function PlaylistConditions.validate(input)
  local visiting, nodes = {}, 0
  local function visit(node, depth, path)
    nodes = nodes + 1
    if nodes > PlaylistConditions.MAX_NODES or depth > PlaylistConditions.MAX_DEPTH then
      fail(path, 'tree limit exceeded')
    end
    if type(node) ~= 'table' then fail(path, 'expected node') end
    if visiting[node] then fail(path, 'cycle') end
    visiting[node] = true
    local out = { kind = node.kind }
    if node.kind == 'and' or node.kind == 'or' then
      fields(node, { kind = true, children = true }, path)
      out.children = {}
      for i = 1, array(node.children, path .. '.children') do
        out.children[i] = visit(node.children[i], depth + 1, path .. '.children[' .. i .. ']')
      end
    elseif node.kind == 'not' then
      fields(node, { kind = true, child = true }, path)
      out.child = visit(node.child, depth + 1, path .. '.child')
    elseif node.kind == 'rule' then
      fields(node, { kind = true, id = true, args = true }, path)
      local spec = ConditionRegistry.rules[node.id]
      if not spec then fail(path, 'unknown rule ' .. tostring(node.id)) end
      if array(node.args, path .. '.args') ~= #spec.arguments then
        fail(path, 'wrong argument count')
      end
      out.id, out.args = node.id, {}
      for i = 1, #spec.arguments do
        local kind = spec.arguments[i]
        out.args[i] = argument(node.args[i], kind, path .. '.args[' .. i .. ']')
      end
    elseif node.kind == 'state' then
      fields(node, { kind = true, id = true, op = true, value = true }, path)
      local spec = ConditionRegistry.states[node.id]
      if not spec then fail(path, 'unknown state ' .. tostring(node.id)) end
      if
        not operators[node.op]
        or (spec.valueType ~= 'number' and node.op ~= 'eq' and node.op ~= 'ne')
      then
        fail(path, 'unsupported comparison')
      end
      out.id, out.op = node.id, node.op
      out.value = literal(node.value, spec.valueType, path .. '.value')
    elseif node.kind == 'own' then
      -- What the playlist file decides with its own Lua.
      fields(node, { kind = true }, path)
    else
      fail(path, 'unknown kind ' .. tostring(node.kind))
    end
    visiting[node] = nil
    return setmetatable(out, metatable)
  end
  return visit(input, 1, 'root')
end

local function equal(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= 'table' then return a == b end
  for k, v in pairs(a) do
    if not equal(v, b[k]) then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

metatable.__eq = equal
PlaylistConditions.equals = equal
PlaylistConditions.clone = PlaylistConditions.validate
function PlaylistConditions.all(children)
  return PlaylistConditions.validate { kind = 'and', children = children }
end

function PlaylistConditions.any(children)
  return PlaylistConditions.validate { kind = 'or', children = children }
end

function PlaylistConditions.not_(child)
  return PlaylistConditions.validate { kind = 'not', child = child }
end

function PlaylistConditions.rule(id, ...)
  return PlaylistConditions.validate { kind = 'rule', id = id, args = { ... } }
end

function PlaylistConditions.own() return PlaylistConditions.validate { kind = 'own' } end

---Whether a tree asks the playlist file's own Lua anything.
function PlaylistConditions.usesOwn(node)
  if node.kind == 'own' then return true end
  if node.child then return PlaylistConditions.usesOwn(node.child) end
  local children = node.children
  for i = 1, children and #children or 0 do
    if PlaylistConditions.usesOwn(children[i]) then return true end
  end
  return false
end

function PlaylistConditions.state(id, op, value)
  return PlaylistConditions.validate { kind = 'state', id = id, op = op, value = value }
end

local function plain(value)
  if type(value) ~= 'table' then return value end
  local out = {}
  for k, v in pairs(value) do
    out[k] = plain(v)
  end
  return out
end

function PlaylistConditions.serialize(ast)
  return { version = PlaylistConditions.VERSION, root = plain(PlaylistConditions.validate(ast)) }
end

local function migrateDocument(data)
  if data.version == PlaylistConditions.VERSION then return data end
  fail('document', 'unsupported version ' .. tostring(data.version))
end

function PlaylistConditions.deserialize(data)
  fields(data, { version = true, root = true }, 'document')
  data = migrateDocument(data)
  return PlaylistConditions.validate(data.root)
end

-- A text field, which a playlist can be pasted in, takes # for the start of a color.
local function quote(s)
  return '"'
    .. s:gsub('[%z\1-\31\\"#]', function(c)
      if c == '\\' then
        return '\\\\'
      elseif c == '"' then
        return '\\"'
      end
      return string.format('\\%03d', string.byte(c))
    end)
    .. '"'
end

local function lua(value)
  if type(value) == 'string' then return quote(value) end
  if type(value) ~= 'table' then return tostring(value) end
  local keys, parts = {}, {}
  for k in pairs(value) do
    keys[#keys + 1] = k
  end
  table.sort(keys, function(a, b)
    if type(a) == type(b) then return a < b end
    return type(a) < type(b)
  end)
  for i = 1, #keys do
    local k = keys[i]
    parts[#parts + 1] = '[' .. lua(k) .. '] = ' .. lua(value[k])
  end
  if #parts == 0 then return '{}' end
  return '{ ' .. table.concat(parts, ', ') .. ' }'
end

PlaylistConditions.literal = lua

---A stored argument as the rule takes it.
local function native(value, kind)
  local result = {}
  if kind == 'nameSet' or kind == 'services' or kind == 'objects' then
    for i = 1, #value do
      result[value[i]] = true
    end
  elseif kind == 'ranges' then
    for i = 1, #value do
      result[value[i].name] = { min = value[i].min, max = value[i].max }
    end
  elseif kind == 'level' then
    result[value.mode] = { min = value.min, max = value.max }
  else
    return value
  end
  return result
end

---A rule takes one range for a name. One that has several for it is as good as a rule for each.
---@param node S3maphoreConditionNode
---@return S3maphoreConditionNode? either Nil when no name has more than one.
local function separated(node)
  if ConditionRegistry.rules[node.id].arguments[1] ~= 'ranges' then return end

  local rules, timesSeen = {}, {}
  for i = 1, #node.args[1] do
    local entry = node.args[1][i]
    local times = (timesSeen[entry.name] or 0) + 1
    timesSeen[entry.name] = times
    rules[times] = rules[times] or { args = { {} }, id = node.id, kind = 'rule' }
    local entries = rules[times].args[1]
    entries[#entries + 1] = entry
  end
  if rules[2] then return { children = rules, kind = 'or' } end
end

local Comparisons = { eq = '==', ge = '>=', gt = '>', le = '<=', lt = '<', ne = '~=' }

---The items of a table over as many lines as there are.
local function block(items, indent)
  if #items == 0 then return '{}' end
  local inner = indent .. '  '
  local lines = {}
  for i = 1, #items do
    lines[i] = inner .. items[i] .. ','
  end
  return '{\n' .. table.concat(lines, '\n') .. '\n' .. indent .. '}'
end

local function quoted(values)
  local result = {}
  for i = 1, #values do
    result[i] = quote(values[i])
  end
  return result
end

---An argument as a playlist file gives it to `When`.
local function written(value, kind, indent)
  if kind == 'objects' and value.tileset then return 'Tilesets.' .. value.tileset end
  if kind == 'patterns' then
    local inner = indent .. '  '
    local parts = { 'allowed = ' .. block(quoted(value.allowed), inner) }
    if #value.disallowed > 0 then
      parts[2] = 'disallowed = ' .. block(quoted(value.disallowed), inner)
    end
    return block(parts, indent)
  end
  if type(value) == 'table' and type(value[1]) == 'string' then
    return block(quoted(value), indent)
  end
  return lua(native(value, kind))
end

---A condition as a playlist file declares it, with `When`.
---@param node S3maphoreConditionNode
---@param indent? string What stands before the line it starts on.
---@return string
function PlaylistConditions.source(node, indent)
  indent = indent or ''
  if node.kind == 'not' then
    return 'When.isNot(' .. PlaylistConditions.source(node.child, indent) .. ')'
  end
  if node.kind == 'and' or node.kind == 'or' then
    local children = {}
    for i = 1, #node.children do
      children[i] = PlaylistConditions.source(node.children[i], indent .. '  ')
    end
    return 'When.' .. (node.kind == 'and' and 'all ' or 'any ') .. block(children, indent)
  end
  if node.kind == 'state' then
    local value = lua(node.value)
    if node.op ~= 'eq' then value = quote(Comparisons[node.op]) .. ', ' .. value end
    return 'When.' .. node.id .. '(' .. value .. ')'
  end
  assert(node.kind == 'rule', 'The code of a playlist file cannot be written out')
  local either = separated(node)
  if either then return PlaylistConditions.source(either, indent) end

  local kinds, args = ConditionRegistry.rules[node.id].arguments, {}
  for i = 1, #kinds do
    args[i] = written(node.args[i], kinds[i], indent)
  end
  return 'When.' .. node.id .. '(' .. table.concat(args, ', ') .. ')'
end

local function generate(ast)
  local constants = {}
  local function expression(node)
    if node.kind == 'and' or node.kind == 'or' then
      if #node.children == 0 then return node.kind == 'and' and 'true' or 'false' end
      local parts = {}
      for i = 1, #node.children do
        parts[i] = expression(node.children[i])
      end
      return '(' .. table.concat(parts, node.kind == 'and' and ' and ' or ' or ') .. ')'
    elseif node.kind == 'not' then
      return '(not ' .. expression(node.child) .. ')'
    elseif node.kind == 'own' then
      return '(not not OwnCheck(Playback))'
    elseif node.kind == 'state' then
      local field = 'Playback.state.' .. node.id
      if node.op == 'eq' or node.op == 'ne' then
        return '(' .. field .. ' ' .. operators[node.op] .. ' ' .. lua(node.value) .. ')'
      end
      return '('
        .. field
        .. ' ~= nil and '
        .. field
        .. ' '
        .. operators[node.op]
        .. ' '
        .. lua(node.value)
        .. ')'
    end
    local either = separated(node)
    if either then return expression(either) end

    local args, spec = {}, ConditionRegistry.rules[node.id]
    for i = 1, #node.args do
      local arg = node.args[i]
      -- A tileset stays the table every playlist shares, which the rules keep their answers by.
      local text = type(arg) == 'table' and arg.tileset and 'Tilesets.' .. arg.tileset
        or lua(native(arg, spec.arguments[i]))
      constants[#constants + 1] = 'local conditionArg' .. (#constants + 1) .. ' = ' .. text
      args[i] = 'conditionArg' .. #constants
    end
    return '(not not Playback.rules.' .. node.id .. '(' .. table.concat(args, ', ') .. '))'
  end
  local result = expression(ast)
  return table.concat(constants, '\n'), 'function()\n  return ' .. result .. '\nend'
end

function PlaylistConditions.emit(ast) return generate(PlaylistConditions.validate(ast)) end

---@param node table A validated condition.
---@return nil
local function prepare(node)
  if node.children then
    for i = 1, #node.children do
      prepare(node.children[i])
    end
  elseif node.child then
    prepare(node.child)
  elseif node.kind == 'rule' and Preparers[node.id] then
    Preparers[node.id](unpack(node.args))
  end
end

---@param ownCheck? ValidPlaylistCallback What a tree that uses it takes for the playlist's own check.
function PlaylistConditions.compile(ast, playback, loadCode, ownCheck)
  ast = PlaylistConditions.validate(ast)
  prepare(ast)
  local declarations, callback = generate(ast)
  loadCode = loadCode or require('openmw.util').loadCode
  local chunk = loadCode(
    declarations .. '\nreturn ' .. callback,
    { OwnCheck = ownCheck, Playback = playback, Tilesets = Tilesets }
  )
  return chunk()
end
return PlaylistConditions
