---@module 'doc.s3maphoreTypes'
---@omw-context player

---What the "When it plays" tab shows and does, without any UI: the condition as rows, the fields of
---one rule, and the edits to the tree. A path is the child index at each step from the root; the
---child of a NOT is index 1. An edit returns the new root and leaves the one it was given alone.

local Choices = require 'scripts.s3.music.playlistEditor.choices'
local Mistakes = require 'scripts.s3.music.nearby.mistakes'
local NumberArguments = require 'scripts.s3.music.playlistEditor.numberArguments'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Text = require 'scripts.s3.music.text'

local Registry = PlaylistConditions.registry

local Assert, MathFloor, MathHuge, PCall, StrFind, StrFormat, StrGsub, StrLower, StrUpper, TableConcat, TableInsert, TableRemove, ToNumber, ToString =
  assert,
  math.floor,
  math.huge,
  pcall,
  string.find,
  string.format,
  string.gsub,
  string.lower,
  string.upper,
  table.concat,
  table.insert,
  table.remove,
  tonumber,
  tostring

local ShownValues = 3

local EqualityOperators = { 'eq', 'ne' }
local NumberOperators = { 'lt', 'le', 'gt', 'ge', 'eq', 'ne' }
local OppositeOperators = { eq = 'ne', ge = 'lt', gt = 'le', le = 'gt', lt = 'ge', ne = 'eq' }

local NameWidth, NumberWidth = 230, 60
local ExactNameWidth, ExactNumberWidth = 170, 45
local Stats = { 'health', 'magicka', 'fatigue' }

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

---A new rule of a kind from the registry, as it is before anything is filled in.
---@param spec S3maphoreConditionSpec
---@return S3maphoreConditionNode
function ConditionTree.newNode(spec)
  if spec.kind == 'state' then
    ---@type string|number|boolean
    local value = spec.choices and spec.choices[1] or ''
    if spec.valueType == 'boolean' then
      value = true
    elseif spec.valueType == 'number' then
      value = spec.percent and 0.5 or 0
    end
    return PlaylistConditions.state(spec.id, spec.percent and 'lt' or 'eq', value)
  end

  local args = {}
  for index = 1, #spec.arguments do
    local kind = spec.arguments[index]
    if kind == 'patterns' then
      args[index] = { allowed = {}, disallowed = {} }
    elseif kind == 'hour' then
      -- The whole day, until it is narrowed.
      args[index] = index == 1 and 0 or 24
    elseif kind == 'level' then
      args[index] = { min = 0, mode = 'absolute' }
    elseif kind == 'count' then
      args[index] = { min = 1, type = 'Container' }
    elseif NumberArguments[kind] then
      args[index] = spec.defaults[kind]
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

---What the picker calls a rule before it says anything.
---@param spec S3maphoreConditionSpec
---@return string
function ConditionTree.label(spec)
  local isWhole = spec.valueType == 'boolean' or #spec.arguments == 0 and spec.kind == 'rule'
  return Text(StrFormat(isWhole and 'Condition_%s' or 'Condition_%s_Name', spec.id))
end

---@param first string
---@param rest string
---@return string
local function capitalized(first, rest) return StrFormat('%s%s', StrUpper(first), rest) end

---A name that is stored in lower case, as it is written.
---@param name string
---@return string
function ConditionTree.titled(name) return (StrGsub(name, '(%a)([%w\']*)', capitalized)) end

---What to call a value of a rule. Names of places and people are stored in lower case.
---@param spec S3maphoreConditionSpec
---@param value string
---@return string
function ConditionTree.valueName(spec, value)
  local name = Choices.name(spec.options, value)
  return spec.titled and name == value and ConditionTree.titled(value) or name
end

---The first few of a list, as one would say them.
---@param items string[]
---@param every? boolean Whether all of them are needed, not any one.
---@return string
local function spoken(items, every)
  local count = #items
  if count == 0 then return Text 'ListEmpty' end
  if count == 1 then return items[1] end

  local shown = count > ShownValues and ShownValues or count - 1
  local first = TableConcat(items, Text 'ListSeparator', 1, shown)
  if count > ShownValues then
    return Text('ListMore', { count = count - ShownValues, items = first })
  end
  return Text(every and 'ListAnd' or 'ListOr', { items = first, last = items[count] })
end

---@param spec S3maphoreConditionSpec
---@param values string[]
---@return string[]
local function namesOf(spec, values)
  local names = {}
  for index = 1, #values do
    names[index] = ConditionTree.valueName(spec, values[index])
  end
  return names
end

---@param bounds NumericPresenceMapData
---@param unit? string The message a number is put in.
---@return string? range Nil when nothing limits it.
local function rangeText(bounds, unit)
  local from, to = bounds.min and ToString(bounds.min), bounds.max and ToString(bounds.max)
  if unit then
    from = bounds.min and Text(unit, { value = ToString(MathFloor(100 * bounds.min + 0.5)) })
    to = bounds.max and Text(unit, { value = ToString(MathFloor(100 * bounds.max + 0.5)) })
  end
  if from and from == to then return from end
  if from and to then return Text('RangeBetween', { from = from, to = to }) end
  if from then return Text('RangeFrom', { from = from }) end
  if to then return Text('RangeTo', { to = to }) end
end

-- What a rule's message is filled in with, by the kind of argument it takes.
---@type table<string, fun(node: S3maphoreConditionNode, spec: S3maphoreConditionSpec): table<string, string>, string?>
local Fillers = {
  count = function(node)
    local rule = node.args[1]
    return {
      range = rangeText(rule) or Text 'RangeAny',
      type = Choices.name('ObjectType', rule.type),
    }
  end,
  grids = function(node)
    local squares = {}
    for index = 1, #node.args[1] do
      local square = node.args[1][index]
      squares[index] = StrFormat('%d, %d', square.x, square.y)
    end
    return { values = spoken(squares) }
  end,
  hour = function(node) return { from = ToString(node.args[1]), to = ToString(node.args[2]) } end,
  level = function(node)
    local rule = node.args[1]
    return { range = rangeText(rule) or Text 'RangeAny' }, rule.mode
  end,
  objects = function(node, spec)
    local objects = node.args[1]
    if objects.tileset then
      return { tileset = Choices.name('Tileset', objects.tileset) }, 'Tileset'
    end
    return { values = spoken(namesOf(spec, objects)) }
  end,
  patterns = function(node)
    local patterns = node.args[1]
    local excludes = #patterns.disallowed > 0
    return {
      but = excludes and spoken(patterns.disallowed) or '',
      values = spoken(patterns.allowed),
    },
      excludes and 'But' or nil
  end,
  ranges = function(node, spec)
    local entries = {}
    for index = 1, #node.args[1] do
      local entry = node.args[1][index]
      local name, range = Choices.name(spec.options, entry.name), rangeText(entry)
      local message = spec.options == 'Quest' and 'RangeEntryQuest' or 'RangeEntry'
      if spec.exact then
        message, range = 'RangeEntryVariable', range or Text 'RangeAnyNumber'
      end
      entries[index] = range and Text(message, { name = name, range = range }) or name
    end
    return { values = spoken(entries) }
  end,
  services = function(node, spec) return { values = spoken(namesOf(spec, node.args[1]), true) } end,
  stats = function(node)
    local entries, stats = {}, node.args[1]
    for index = 1, #Stats do
      local bounds = stats[Stats[index]]
      local range = bounds and rangeText(bounds, 'Percent')
      if range then
        entries[#entries + 1] =
          Text('RangeEntry', { name = Text(StrFormat('Stat_%s', Stats[index])), range = range })
      end
    end
    return { values = spoken(entries, true) }
  end,
}

---@param node S3maphoreConditionNode
---@param negated boolean
---@return string
local function leafSummary(node, negated)
  if node.kind == 'own' then return Text(negated and 'Condition_own_Not' or 'Condition_own') end

  local spec = specOf(node)
  local key, variant = StrFormat('Condition_%s', node.id), nil
  ---@type table<string, string|number>?
  local values

  if node.kind == 'state' then
    local operator = negated and OppositeOperators[node.op] or node.op
    if spec.valueType == 'number' then
      local value = spec.percent
          and Text('Percent', { value = ToString(MathFloor(100 * node.value + 0.5)) })
        or ToString(node.value)
      return Text(key, { comparison = Text(StrFormat('Compare_%s', operator), { value = value }) })
    end

    local isSo = operator == 'eq'
    if spec.valueType == 'boolean' then
      isSo = isSo == node.value
    else
      local name = node.value == '' and Text 'ListEmpty'
        or ConditionTree.valueName(spec, node.value --[[@as string]])
      values = { values = name }
    end
    return Text(isSo and key or StrFormat('%s_Not', key), values)
  end

  local first = spec.arguments[1]
  if first then
    local fill = Fillers[first]
    if fill then
      values, variant = fill(node, spec)
    elseif NumberArguments[first] then
      values = {}
    else
      values = { values = spoken(namesOf(spec, node.args[1])) }
    end
  end
  for index = 1, values and #spec.arguments or 0 do
    local kind = spec.arguments[index]
    local number = NumberArguments[kind]
    if number then values[kind] = number.spoken(node.args[index]) end
  end
  if variant then key = StrFormat('%s_%s', key, variant) end
  return Text(negated and StrFormat('%s_Not', key) or key, values)
end

---One line that says what a rule checks.
---@param node S3maphoreConditionNode
---@return string
function ConditionTree.summary(node)
  local negated = false
  while node.kind == 'not' do
    negated, node = not negated, Assert(node.child)
  end

  if isGroup(node) then
    return Text(StrFormat(negated and 'Group_%s_Not' or 'Group_%s', node.kind))
  end
  return leafSummary(node, negated)
end

---What is the case while a rule is not met. Of a place name that has to contain one thing and not
---another, only what is wrong with the name of the place the player is in.
---@param node S3maphoreConditionNode
---@param placeName string
---@return string
function ConditionTree.whyNot(node, placeName)
  if node.kind == 'rule' and node.id == 'cellNameMatch' then
    local patterns = node.args[1]
    for index = 1, #patterns.disallowed do
      local pattern = patterns.disallowed[index]
      if StrFind(placeName, pattern, 1, true) then
        return ConditionTree.summary(
          PlaylistConditions.rule('cellNameMatch', { allowed = { pattern }, disallowed = {} })
        )
      end
    end
    node = PlaylistConditions.rule('cellNameMatch', { allowed = patterns.allowed, disallowed = {} })
  end
  return ConditionTree.summary { kind = 'not', child = node }
end

---Whether a rule with nothing filled in can never match.
---@param node S3maphoreConditionNode
---@return boolean
local function isBlank(node)
  if node.kind == 'state' then return node.op == 'eq' and node.value == '' end
  local kind, value = specOf(node).arguments[1], node.args[1]
  if kind == 'patterns' then return #value.allowed == 0 end
  if kind == 'objects' then return not value.tileset and #value == 0 end
  if
    kind == 'nameSet'
    or kind == 'stringList'
    or kind == 'lowerList'
    or kind == 'ranges'
    or kind == 'grids'
  then
    return #value == 0
  end
  return false
end

---Whether a tree matches everywhere, or nowhere, as far as that is plain from its shape.
---@param node S3maphoreConditionNode
---@return boolean? matches Nil when it depends.
function ConditionTree.settled(node)
  if node.kind == 'own' then return end
  if node.kind == 'not' then
    local inner = ConditionTree.settled(node.child)
    if inner ~= nil then return not inner end
    return
  end

  if isGroup(node) then
    -- One child that settles the group, or all of them the other way.
    local decisive = node.kind == 'or'
    local all = true
    for index = 1, #node.children do
      local child = ConditionTree.settled(node.children[index])
      if child == decisive then return decisive end
      all = all and child ~= nil
    end
    if all then return not decisive end
    return
  end

  if isBlank(node) then return false end
  if node.id == 'timeOfDay' and node.args[1] == 0 and node.args[2] == 24 then return true end
end

---Whether a rule is a plain yes or no, whose opposite is one of its values.
---@param node S3maphoreConditionNode
---@return boolean
function ConditionTree.isYesOrNo(node)
  return node.kind == 'state' and specOf(node).valueType == 'boolean'
end

---The first few rules of a tree in one sentence, for saying when a playlist plays.
---@param root S3maphoreConditionNode
---@return string
function ConditionTree.sentence(root)
  if root.kind ~= 'and' then return ConditionTree.summary(root) end

  local parts = {}
  for index = 1, #root.children do
    if index > ShownValues then
      return Text('SentenceMore', {
        count = #root.children - ShownValues,
        items = TableConcat(parts, Text 'SentenceSeparator'),
      })
    end
    parts[index] = ConditionTree.summary(root.children[index])
  end
  return TableConcat(parts, Text 'SentenceSeparator')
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

---What is typed, as a condition stores it.
---@param items string[]
---@return string[]
local function lowered(items)
  local result = filled(items)
  for index = 1, #result do
    result[index] = StrLower(result[index])
  end
  return result
end

---@param text string
---@return integer? hour
---@return string? problem
local function parseHour(text)
  local hour = ToNumber(text)
  if not hour or hour < 0 or hour > 24 or hour ~= MathFloor(hour) then
    return nil, Text 'ProblemHour'
  end
  return hour
end

---@param text string
---@return number? value
---@return string? problem
local function parseNumber(text)
  local value = ToNumber(text)
  if not value or value ~= value or value == MathHuge or value == -MathHuge then
    return nil, Text 'ProblemNumber'
  end
  return value
end

---@param text string
---@return number? value Nil without a problem is no limit.
---@return string? problem
local function parseLimit(text)
  if text == '' then return end
  return parseNumber(text)
end

---@param text string
---@return integer? value
---@return string? problem
local function parseWhole(text)
  local value, problem = parseNumber(text)
  if value and value ~= MathFloor(value) then return nil, Text 'ProblemWhole' end
  return value, problem
end

---@param text string
---@return number? value
---@return string? problem
local function parsePercent(text)
  local value, problem = parseNumber(text)
  return value and value / 100, problem
end

---@param text string
---@return number? value
---@return string? problem
local function parsePercentLimit(text)
  if text == '' then return end
  return parsePercent(text)
end

---@param text string
---@return string
local function parseText(text) return text end

---@param value number?
---@return integer?
local function asPercent(value) return value and MathFloor(100 * value + 0.5) or nil end

---@param prefix string
---@param values string[]
---@return table<string, string>
local function labelled(prefix, values)
  local labels = {}
  for index = 1, #values do
    labels[values[index]] = Text(StrFormat('%s_%s', prefix, values[index]))
  end
  return labels
end

---The two ends of a range, either of which can be left empty.
---@param fields S3maphoreConditionField[]
---@param range NumericPresenceMapData
---@param rangeOf fun(node: S3maphoreConditionNode): NumericPresenceMapData
---@return nil
local function addRange(fields, range, rangeOf)
  fields[#fields + 1] = {
    key = 'min',
    kind = 'text',
    label = Text 'FieldAtLeast',
    parse = parseLimit,
    value = range.min,
    width = NumberWidth,
    store = function(target, value) rangeOf(target).min = value end,
  }
  fields[#fields + 1] = {
    key = 'max',
    kind = 'text',
    label = Text 'FieldAtMost',
    parse = parseLimit,
    value = range.max,
    width = NumberWidth,
    store = function(target, value) rangeOf(target).max = value end,
  }
end

---Ranges that are mostly one value, which has a column of its own. Whichever of the value and the
---range was typed last is the one that counts.
---@param fields S3maphoreConditionField[]
---@param node S3maphoreConditionNode
---@param spec S3maphoreConditionSpec
---@return nil
local function addExactRanges(fields, node, spec)
  local rows = {}
  for index = 1, #node.args[1] do
    local entry = node.args[1][index]
    local isExact = entry.min ~= nil and entry.min == entry.max
    rows[index] = {
      exact = isExact,
      is = isExact and entry.min or nil,
      max = not isExact and entry.max or nil,
      min = not isExact and entry.min or nil,
      name = entry.name,
    }
  end

  fields[1] = {
    columns = {
      {
        key = 'name',
        label = '',
        options = spec.options,
        parse = parseText,
        width = ExactNameWidth,
      },
      { key = 'is', label = Text 'FieldIs', parse = parseLimit, width = ExactNumberWidth },
      { key = 'min', label = Text 'FieldOrFrom', parse = parseLimit, width = ExactNumberWidth },
      { key = 'max', label = Text 'FieldTo', parse = parseLimit, width = ExactNumberWidth },
    },
    emptyHint = Text 'HintNever',
    key = 'entries',
    kind = 'rows',
    label = Text 'FieldAnyOf',
    options = spec.options,
    value = rows,
    blank = function() return { exact = true, is = 1, name = '' } end,
    store = function(target, items)
      local entries = {}
      for index = 1, #items do
        local item = items[index]
        if item.is and (item.min or item.max) then
          if item.exact then
            item.is = nil
          else
            item.min, item.max = nil, nil
          end
        end
        item.exact = item.is ~= nil

        local name = item.name:match '^%s*(.-)%s*$'
        if name ~= '' then
          entries[#entries + 1] = {
            max = item.is or item.max,
            min = item.is or item.min,
            name = name,
          }
        end
      end
      target.args[1] = entries
    end,
  }
end
-- What can be wrong with what a rule is filled in with, although it has the right form.
---@type table<string, fun(value: any): string?>
local Checks = {
  nearObject = Mistakes.objects,
  nearObjectMatch = Mistakes.patterns,
  tilesetShare = Mistakes.pieces,
}

-- The fields of a rule, by the kind of argument it takes.
---@type table<string, fun(fields: S3maphoreConditionField[], node: S3maphoreConditionNode, spec: S3maphoreConditionSpec)>
local FieldBuilders = {
  count = function(fields, node)
    ---@return NumericPresenceMapData
    local function rangeOf(target) return target.args[1] end
    local types = Choices.list 'ObjectType'
    local choices, labels = {}, {}
    for index = 1, #types do
      choices[index] = types[index].value
      labels[types[index].value] = types[index].label
    end
    fields[1] = {
      choices = choices,
      key = 'type',
      kind = 'choice',
      label = Text 'FieldType',
      labels = labels,
      value = node.args[1].type,
      store = function(target, value) target.args[1].type = value end,
    }
    addRange(fields, node.args[1], rangeOf)
  end,

  grids = function(fields, node, spec)
    fields[1] = {
      columns = {
        { key = 'x', label = 'X', parse = parseWhole, width = NumberWidth },
        { key = 'y', label = 'Y', parse = parseWhole, width = NumberWidth },
      },
      emptyHint = Text 'HintNever',
      here = spec.here,
      key = 'squares',
      kind = 'rows',
      label = Text 'FieldSquares',
      value = node.args[1],
      blank = function() return { x = 0, y = 0 } end,
      store = function(target, rows) target.args[1] = rows end,
    }
  end,

  hour = function(fields, node)
    for index = 1, 2 do
      fields[index] = {
        key = StrFormat('hour%d', index),
        kind = 'text',
        label = Text(index == 1 and 'FieldFromHour' or 'FieldToHour'),
        parse = parseHour,
        value = node.args[index],
        width = NumberWidth,
        store = function(target, hour) target.args[index] = hour end,
      }
    end
  end,

  level = function(fields, node)
    ---@return NumericPresenceMapData
    local function rangeOf(target) return target.args[1] end
    local modes = { 'absolute', 'relative' }
    fields[1] = {
      choices = modes,
      key = 'mode',
      kind = 'choice',
      label = Text 'FieldCompared',
      labels = labelled('Level', modes),
      value = node.args[1].mode,
      store = function(target, value) target.args[1].mode = value end,
    }
    addRange(fields, node.args[1], rangeOf)
  end,

  objects = function(fields, node, spec)
    local objects, check = node.args[1], Checks[spec.id]
    local tilesets = Choices.list 'Tileset'
    local choices, labels = { '' }, { [''] = Text 'TilesetNone' }
    for index = 1, #tilesets do
      local tileset, label = tilesets[index].value, tilesets[index].label
      choices[index + 1] = tileset
      labels[tileset] = Mistakes.objects { tileset = tileset }
          and Text('TilesetMissing', { tileset = label })
        or label
    end
    fields[1] = {
      choices = choices,
      key = 'tileset',
      kind = 'choice',
      label = Text 'FieldTileset',
      labels = labels,
      rebuilds = true,
      value = objects.tileset or '',
      store = function(target, value) target.args[1] = value ~= '' and { tileset = value } or {} end,
    }
    if objects.tileset then return end
    fields[2] = {
      check = check and function(items) return check(lowered(items)) end,
      emptyHint = Text 'HintNever',
      here = spec.here,
      key = 'values1',
      kind = 'list',
      label = Text 'FieldAnyOf',
      options = spec.options,
      value = objects,
      store = function(target, items) target.args[1] = filled(items) end,
    }
  end,

  patterns = function(fields, node, spec)
    local check = Checks[spec.id]
    fields[1] = {
      check = check and function(items)
        return check { allowed = lowered(items), disallowed = node.args[1].disallowed }
      end,
      emptyHint = Text 'HintNever',
      here = spec.here,
      key = 'allowed',
      kind = 'list',
      label = Text 'FieldContains',
      value = node.args[1].allowed,
      store = function(target, items) target.args[1].allowed = filled(items) end,
    }
    fields[2] = {
      key = 'disallowed',
      kind = 'list',
      label = Text 'FieldButNone',
      value = node.args[1].disallowed,
      store = function(target, items) target.args[1].disallowed = filled(items) end,
    }
  end,

  ranges = function(fields, node, spec)
    Choices.prepare(spec.options)
    if spec.exact then return addExactRanges(fields, node, spec) end

    fields[1] = {
      columns = {
        { key = 'name', label = '', options = spec.options, parse = parseText, width = NameWidth },
        { key = 'min', label = Text 'FieldFrom', parse = parseLimit, width = NumberWidth },
        { key = 'max', label = Text 'FieldTo', parse = parseLimit, width = NumberWidth },
      },
      emptyHint = Text 'HintNever',
      key = 'entries',
      kind = 'rows',
      label = Text 'FieldAnyOf',
      options = spec.options,
      value = node.args[1],
      blank = function() return { name = '' } end,
      store = function(target, rows)
        local entries = {}
        for index = 1, #rows do
          local row = rows[index]
          local name = row.name:match '^%s*(.-)%s*$'
          if name ~= '' then
            entries[#entries + 1] = { max = row.max, min = row.min, name = name }
          end
        end
        target.args[1] = entries
      end,
    }
  end,

  stats = function(fields, node)
    for index = 1, #Stats do
      local stat = Stats[index]
      local bounds = node.args[1][stat] or {}
      for side = 1, 2 do
        local limit = side == 1 and 'min' or 'max'
        fields[#fields + 1] = {
          key = StrFormat('%s_%s', stat, limit),
          kind = 'text',
          label = Text(StrFormat('Field_%s_%s', stat, limit)),
          parse = parsePercentLimit,
          value = asPercent(bounds[limit]),
          width = NumberWidth,
          store = function(target, value)
            local stats = target.args[1]
            local stored = stats[stat] or {}
            stored[limit] = value
            stats[stat] = (stored.min or stored.max) and stored or nil
          end,
        }
      end
    end
  end,
}

---@param fields S3maphoreConditionField[]
---@param node S3maphoreConditionNode
---@param spec S3maphoreConditionSpec
---@return nil
local function addStateFields(fields, node, spec)
  if spec.valueType == 'boolean' then
    fields[1] = {
      choices = { true, false },
      key = 'value',
      kind = 'choice',
      label = Text 'FieldWhen',
      labels = {
        [true] = Text(StrFormat('Condition_%s', spec.id)),
        [false] = Text(StrFormat('Condition_%s_Not', spec.id)),
      },
      value = node.value == (node.op == 'eq'),
      store = function(target, value)
        target.op, target.value = 'eq', value
      end,
    }
    return
  end

  local operators = spec.valueType == 'number' and NumberOperators or EqualityOperators
  fields[1] = {
    choices = operators,
    key = 'op',
    kind = 'choice',
    label = Text 'FieldComparison',
    labels = labelled('Operator', operators),
    value = node.op,
    store = function(target, value) target.op = value end,
  }

  ---@type S3maphoreConditionField
  local field = {
    key = 'value',
    kind = 'text',
    label = Text 'FieldValue',
    parse = parseText,
    value = node.value,
    store = function(target, value) target.value = value end,
  }
  fields[2] = field

  if spec.percent then
    field.label, field.parse, field.width = Text 'FieldPercent', parsePercent, NumberWidth
    field.value = asPercent(node.value --[[@as number]])
  elseif spec.valueType == 'number' then
    field.parse, field.width = parseNumber, NumberWidth
  elseif spec.choices then
    field.kind, field.choices = 'choice', spec.choices
    field.labels = labelled(spec.options, spec.choices)
    if not field.labels[node.value] then
      -- A value from elsewhere is shown as it is, not swapped for the first one on the list.
      field.choices = { node.value }
      for index = 1, #spec.choices do
        field.choices[index + 1] = spec.choices[index]
      end
    end
  end
end

---@param fields S3maphoreConditionField[]
---@param node S3maphoreConditionNode
---@param spec S3maphoreConditionSpec
---@return nil
local function addNumberFields(fields, node, spec)
  for index = 1, #spec.arguments do
    local kind = spec.arguments[index]
    local number = NumberArguments[kind]
    if number then
      fields[#fields + 1] = {
        key = kind,
        kind = 'text',
        label = Text(number.label),
        parse = number.parse,
        value = number.shown(node.args[index]),
        width = NumberWidth,
        store = function(target, value) target.args[index] = value end,
      }
    end
  end
end

---The values one rule is made of, each with how to read what was typed and how to store it.
---@param node S3maphoreConditionNode A rule or a state.
---@return S3maphoreConditionField[]
function ConditionTree.fields(node)
  if node.kind == 'own' then return {} end

  local spec, fields = specOf(node), {}
  if node.kind == 'state' then
    addStateFields(fields, node, spec)
    return fields
  end

  local kind = spec.arguments[1]
  if not kind then return fields end
  if FieldBuilders[kind] or NumberArguments[kind] then
    if FieldBuilders[kind] then FieldBuilders[kind](fields, node, spec) end
    addNumberFields(fields, node, spec)
    return fields
  end

  fields[1] = {
    closed = spec.closed,
    emptyHint = Text(kind == 'services' and 'HintAnyone' or 'HintNever'),
    here = spec.here,
    key = 'values1',
    kind = 'list',
    label = Text(kind == 'services' and 'FieldAllOf' or 'FieldAnyOf'),
    options = spec.options,
    spec = spec,
    value = node.args[1],
    store = function(target, items) target.args[1] = filled(items) end,
  }
  return fields
end

return ConditionTree
