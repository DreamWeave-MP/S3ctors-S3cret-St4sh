---@module 'doc.s3maphoreTypes'
---@omw-context player

---What the Conditions tab shows and does, without any UI: the condition as rows, the fields of one
---condition, and the edits to the tree. A path is the child index at each step from the root; the
---child of a NOT is index 1. An edit returns the new root and leaves the one it was given alone.

local PlaylistConditions = require 'scripts.s3.music.playlistConditions'

local Registry = PlaylistConditions.registry

local Assert, MathFloor, MathHuge, PCall, StrFormat, TableConcat, TableInsert, TableRemove, ToNumber, ToString, Type =
  assert,
  math.floor,
  math.huge,
  pcall,
  string.format,
  table.concat,
  table.insert,
  table.remove,
  tonumber,
  tostring,
  type

local ShownValues = 3

local Choices = {
  movementMode = { 'standing', 'walking', 'running', 'sneaking', 'swimming', 'flying' },
  playlistTimeOfDay = { 'night', 'morning', 'afternoon', 'evening' },
  selectedSpellSchool = {
    'alteration',
    'conjuration',
    'destruction',
    'illusion',
    'mysticism',
    'restoration',
  },
}

local EqualityOperators = { 'eq', 'ne' }
local NumberOperators = { 'eq', 'ne', 'lt', 'le', 'gt', 'ge' }
local OperatorLabels = {
  eq = 'is',
  ne = 'is not',
  lt = 'is less than',
  le = 'is at most',
  gt = 'is more than',
  ge = 'is at least',
}

local GroupSummaries = {
  ['and'] = { [false] = 'All of these match', [true] = 'Not all of these match' },
  ['or'] = { [false] = 'Any of these match', [true] = 'None of these match' },
}

local ConditionTree = {}

---@param node S3maphoreConditionNode
---@return boolean
local function isGroup(node) return node.kind == 'and' or node.kind == 'or' end

ConditionTree.isGroup = isGroup

---@param path integer[]
---@param index? integer
---@return integer[]
local function extended(path, index)
  local result = {}
  for depth = 1, #path do
    result[depth] = path[depth]
  end
  if index then result[#result + 1] = index end
  return result
end

---@param path integer[]
---@return integer[]
local function parentOf(path)
  local result = extended(path)
  result[#result] = nil
  return result
end

---@param path integer[]
---@return string
function ConditionTree.key(path) return TableConcat(path, '.') end

---@param root S3maphoreConditionNode
---@param path integer[]
---@return S3maphoreConditionNode?
function ConditionTree.at(root, path)
  local node = root
  for depth = 1, #path do
    if node.kind == 'not' then
      node = node.child
    elseif node.children then
      node = node.children[path[depth]]
    else
      return
    end
    if not node then return end
  end
  return node
end

---@param root S3maphoreConditionNode
---@param path integer[]
---@return S3maphoreConditionNode
local function at(root, path)
  return Assert(ConditionTree.at(root, path), 'No condition at this path')
end

---@param root S3maphoreConditionNode
---@param path integer[]
---@param replacement S3maphoreConditionNode
---@return S3maphoreConditionNode root
function ConditionTree.replace(root, path, replacement)
  if #path == 0 then return PlaylistConditions.clone(replacement) end

  local result = PlaylistConditions.clone(root)
  local parent = at(result, parentOf(path))
  if parent.kind == 'not' then
    parent.child = replacement
  else
    parent.children[path[#path]] = replacement
  end
  return PlaylistConditions.clone(result)
end

---Take a condition out. A NOT left with nothing to negate goes with it, and a tree left with
---nothing is an empty group.
---@param root S3maphoreConditionNode
---@param path integer[]
---@return S3maphoreConditionNode root
function ConditionTree.remove(root, path)
  if #path == 0 then return PlaylistConditions.all {} end

  local result = PlaylistConditions.clone(root)
  local parentPath = parentOf(path)
  local parent = at(result, parentPath)
  if parent.kind == 'not' then return ConditionTree.remove(root, parentPath) end

  TableRemove(parent.children, path[#path])
  return result
end

---Add a condition to the group at a path. A path that names a single condition gets a group
---around it first.
---@param root S3maphoreConditionNode
---@param path integer[]
---@param node S3maphoreConditionNode
---@return S3maphoreConditionNode root
---@return integer[] path Where the new condition is.
function ConditionTree.add(root, path, node)
  local target = at(root, path)
  if isGroup(target) then
    local group = PlaylistConditions.clone(target)
    TableInsert(group.children, node)
    return ConditionTree.replace(root, path, group), extended(path, #group.children)
  end

  return ConditionTree.replace(root, path, PlaylistConditions.all { target, node }),
    extended(path, 2)
end

---Negate a condition, or stop negating it.
---@param root S3maphoreConditionNode
---@param path integer[]
---@return S3maphoreConditionNode root
function ConditionTree.negate(root, path)
  local node = at(root, path)
  if node.kind == 'not' then return ConditionTree.replace(root, path, node.child) end
  return ConditionTree.replace(root, path, PlaylistConditions.not_(node))
end

---@param root S3maphoreConditionNode
---@param path integer[]
---@param kind 'and'|'or'
---@return S3maphoreConditionNode root
function ConditionTree.setGroupKind(root, path, kind)
  local group = at(root, path)
  return ConditionTree.replace(root, path, { kind = kind, children = group.children })
end

---Change one condition in place. Returns nothing, with the reason, when the result is not valid.
---@param root S3maphoreConditionNode
---@param path integer[]
---@param change fun(node: S3maphoreConditionNode)
---@return S3maphoreConditionNode? root
---@return string? problem
function ConditionTree.update(root, path, change)
  local result = PlaylistConditions.clone(root)
  change(at(result, path))

  local ok, checked = PCall(PlaylistConditions.validate, result)
  if ok then return checked end
  return nil, ToString(checked)
end

---A new condition of a kind from the registry, as it is before anything is filled in.
---@param spec S3maphoreConditionSpec
---@return S3maphoreConditionNode
function ConditionTree.newNode(spec)
  if spec.kind == 'state' then
    ---@type string|number|boolean
    local value = Choices[spec.id] and Choices[spec.id][1] or ''
    if spec.valueType == 'boolean' then
      value = true
    elseif spec.valueType == 'number' then
      value = 0
    end
    return PlaylistConditions.state(spec.id, 'eq', value)
  end

  local args = {}
  for index = 1, #spec.arguments do
    local kind = spec.arguments[index]
    if kind == 'patterns' then
      args[index] = { allowed = {}, disallowed = {} }
    elseif kind == 'hour' then
      -- The whole day, until it is narrowed.
      args[index] = index == 1 and 0 or 24
    else
      args[index] = {}
    end
  end
  return PlaylistConditions.validate { kind = 'rule', id = spec.id, args = args }
end

---@param node S3maphoreConditionNode
---@return S3maphoreConditionSpec
local function specOf(node)
  return node.kind == 'rule' and Registry.rules[node.id] or Registry.states[node.id]
end

---A registry label without the explanation some carry in brackets.
---@param spec S3maphoreConditionSpec
---@return string
local function shortLabel(spec) return (spec.label:gsub('%s*%(.-%)$', '')) end

---@param values string[]
---@return string
local function valueList(values)
  if #values == 0 then return '(no values yet)' end

  local shown = {}
  for index = 1, #values do
    if index > ShownValues then
      return StrFormat('%s and %d more', TableConcat(shown, ', '), #values - ShownValues)
    end
    shown[index] = values[index]
  end
  return TableConcat(shown, ', ')
end

---@param node S3maphoreConditionNode
---@return string
local function leafSummary(node)
  local spec = specOf(node)

  if node.kind == 'state' then
    local value = node.value
    if Type(value) == 'boolean' then
      return StrFormat('%s: %s', shortLabel(spec), value == (node.op == 'eq') and 'yes' or 'no')
    end
    if value == '' then value = '(no value yet)' end
    return StrFormat('%s %s %s', shortLabel(spec), OperatorLabels[node.op], ToString(value))
  end

  if node.id == 'timeOfDay' then
    return StrFormat('Hour is from %d up to %d', node.args[1], node.args[2])
  end

  local first = spec.arguments[1]
  if first == 'patterns' then
    local patterns = node.args[1]
    local contains = StrFormat('Cell name contains %s', valueList(patterns.allowed))
    if #patterns.disallowed == 0 then return contains end
    return StrFormat('%s, but not %s', contains, valueList(patterns.disallowed))
  end
  if first then return StrFormat('%s: %s', shortLabel(spec), valueList(node.args[1])) end
  return shortLabel(spec)
end

---One line that says what a condition checks.
---@param node S3maphoreConditionNode
---@return string
function ConditionTree.summary(node)
  local negated = false
  while node.kind == 'not' do
    negated, node = not negated, Assert(node.child)
  end

  if isGroup(node) then return GroupSummaries[node.kind][negated] end
  if negated then return StrFormat('NOT %s', leafSummary(node)) end
  return leafSummary(node)
end

---The tree from top to bottom, one row a condition, and after each group a row to add to it. A NOT
---has no row of its own: it is part of the condition it negates.
---@param root S3maphoreConditionNode
---@return S3maphoreConditionRow[]
function ConditionTree.rows(root)
  local rows = {}

  ---@param node S3maphoreConditionNode
  ---@param path integer[]
  ---@param depth integer
  ---@return nil
  local function visit(node, path, depth)
    local innerPath, inner, negated = extended(path), node, false
    while inner.kind == 'not' do
      innerPath[#innerPath + 1] = 1
      negated, inner = not negated, Assert(inner.child)
    end

    rows[#rows + 1] = {
      kind = 'condition',
      path = path,
      innerPath = innerPath,
      depth = depth,
      node = inner,
      negated = negated,
      summary = ConditionTree.summary(node),
    }
    if not isGroup(inner) then return end

    for index = 1, #inner.children do
      visit(inner.children[index], extended(innerPath, index), depth + 1)
    end
    rows[#rows + 1] = { kind = 'add', path = innerPath, innerPath = innerPath, depth = depth + 1 }
  end

  visit(root, {}, 0)

  -- A single condition with no group around it still needs somewhere to add the next one.
  if rows[#rows].kind ~= 'add' then
    rows[#rows + 1] = { kind = 'add', path = {}, innerPath = {}, depth = 0 }
  end
  return rows
end

---@param items string[]
---@return string[]
local function filled(items)
  local result = {}
  for index = 1, #items do
    local value = items[index]:match '^%s*(.-)%s*$'
    if value ~= '' then result[#result + 1] = value end
  end
  return result
end

---@param text string
---@return integer? hour
---@return string? problem
local function parseHour(text)
  local hour = ToNumber(text)
  if not hour or hour < 0 or hour > 24 or hour ~= MathFloor(hour) then
    return nil, 'Enter a whole hour from 0 to 24.'
  end
  return hour
end

---@param text string
---@return number? value
---@return string? problem
local function parseNumber(text)
  local value = ToNumber(text)
  if not value or value ~= value or value == MathHuge or value == -MathHuge then
    return nil, 'Enter a number.'
  end
  return value
end

---@param operator string
---@return string
function ConditionTree.operatorLabel(operator) return OperatorLabels[operator] end

---The values one condition is made of, each with how to read what was typed and how to store it.
---@param node S3maphoreConditionNode A rule or a state.
---@return S3maphoreConditionField[]
function ConditionTree.fields(node)
  local spec = specOf(node)
  local fields = {}

  if node.kind == 'state' then
    if spec.valueType == 'boolean' then
      fields[1] = {
        key = 'value',
        kind = 'boolean',
        label = shortLabel(spec),
        value = node.value == (node.op == 'eq'),
        store = function(target, value)
          target.op, target.value = 'eq', value
        end,
      }
      return fields
    end

    fields[1] = {
      key = 'op',
      kind = 'choice',
      label = 'Comparison',
      value = node.op,
      choices = spec.valueType == 'number' and NumberOperators or EqualityOperators,
      labels = OperatorLabels,
      store = function(target, value) target.op = value end,
    }

    local field = {
      key = 'value',
      label = 'Value',
      value = node.value,
      store = function(target, value) target.value = value end,
    }
    fields[2] = field

    local choices = Choices[node.id]
    if choices then
      field.kind, field.choices = 'choice', choices
      local known = false
      for index = 1, #choices do
        known = known or choices[index] == node.value
      end
      -- A value from elsewhere is shown as it is, not swapped for the first one on the list.
      if not known then
        field.choices = { node.value }
        for index = 1, #choices do
          field.choices[index + 1] = choices[index]
        end
      end
    elseif spec.valueType == 'number' then
      field.kind, field.parse = 'text', parseNumber
    else
      field.kind, field.parse = 'text', function(text) return text end
    end
    return fields
  end

  for index = 1, #spec.arguments do
    local kind, value = spec.arguments[index], node.args[index]

    if kind == 'patterns' then
      fields[#fields + 1] = {
        key = 'allowed',
        kind = 'list',
        label = 'Contains any of',
        emptyHint = 'Never matches until a value is added.',
        value = value.allowed,
        store = function(target, items) target.args[index].allowed = filled(items) end,
      }
      fields[#fields + 1] = {
        key = 'disallowed',
        kind = 'list',
        label = 'But none of',
        value = value.disallowed,
        store = function(target, items) target.args[index].disallowed = filled(items) end,
      }
    elseif kind == 'hour' then
      fields[#fields + 1] = {
        key = StrFormat('hour%d', index),
        kind = 'text',
        label = index == 1 and 'From hour' or 'Up to hour',
        value = value,
        parse = parseHour,
        store = function(target, hour) target.args[index] = hour end,
      }
    else
      fields[#fields + 1] = {
        key = StrFormat('values%d', index),
        kind = 'list',
        label = 'Any of',
        emptyHint = 'Never matches until a value is added.',
        value = value,
        store = function(target, items) target.args[index] = filled(items) end,
      }
    end
  end
  return fields
end

return ConditionTree
