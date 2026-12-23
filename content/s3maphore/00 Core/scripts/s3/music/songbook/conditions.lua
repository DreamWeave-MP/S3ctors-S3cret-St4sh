---@module 'doc.s3maphoreTypes'
---@omw-context player

---What a songbook says under When, as a condition. The registry says what each condition takes, so
---one that is added there can be written in a songbook too.

local Amount = require 'scripts.s3.music.songbook.amount'
local Names = require 'scripts.s3.music.songbook.names'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local SongbookText = require 'scripts.s3.music.songbook.text'
local Text = require 'scripts.s3.music.text'

local MathCeil, MathFloor, Next, PCall, StrFind, StrGsub, StrLower, StrMatch, StrSub, ToNumber =
  math.ceil,
  math.floor,
  next,
  pcall,
  string.find,
  string.gsub,
  string.lower,
  string.match,
  string.sub,
  tonumber

local Registry = PlaylistConditions.registry
local EnemyStats = { fatigue = 'fatigue', health = 'health', magicka = 'magicka' }
-- What counts in whole steps, so that more than 5 is 6 or more.
local WholeNumbers = { Actor = true, Faction = true, Quest = true }

-- Where the player is only in one of at a time.
local SingleHere = { grid = true, marker = true, place = true, region = true, weather = true }
-- Whose names can have commas in them.
local WholeNames = { marker = true, place = true }

local SongbookConditions = {}

---@type table<string, boolean>
local YesNo = {
  ['0'] = false,
  ['1'] = true,
  ['false'] = false,
  no = false,
  off = false,
  on = true,
  ['true'] = true,
  yes = true,
}

---@param names string[]
---@return table<string, true>
local function keys(names)
  local result = {}
  for index = 1, #names do
    result[Names.key(names[index])] = true
  end
  return result
end

local AllOf = keys { 'All of', 'All', 'Both', 'All of these', 'And' }
local AnyOf = keys { 'Any of', 'Any', 'Either', 'One of', 'Any of these', 'Or' }
local NoneOf = keys { 'Not', 'None of', 'No', 'Never when', 'Except', 'Unless' }
local ButNot = keys { 'But not', 'Not', 'Except', 'But none of' }
local Tileset = keys { 'Tileset', 'Built from' }

local ObjectTypes, Tilesets =
  { closed = true, options = 'ObjectType' }, { closed = true, options = 'Tileset' }

---@param text string
---@return boolean?
function SongbookConditions.yesNo(text) return YesNo[StrLower(text)] end

---@param entry S3maphoreSongbookEntry
---@param report S3maphoreSongbookReport
---@param takes string What it takes, as a message.
---@return nil
local function refuse(entry, report, takes)
  local given = entry.text or entry.written
  if given then
    report(
      entry.line,
      Text('SongbookBadValue', { key = entry.key, takes = Text(takes), value = given })
    )
  else
    report(entry.line, Text('SongbookNoValue', { key = entry.key, takes = Text(takes) }))
  end
end

---One value of a list, as an entry of its own.
---@param entry S3maphoreSongbookEntry
---@param value S3maphoreSongbookValue
---@return S3maphoreSongbookEntry
local function entryOf(entry, value)
  return { entries = {}, key = entry.key, line = value.line, text = value.text }
end

---Report what is under an entry and has no place there.
---@param entry S3maphoreSongbookEntry
---@param report S3maphoreSongbookReport
---@param known? table<string, true> Keys that are read elsewhere.
---@param isSingle? boolean
---@return boolean ok
local function noOthers(entry, report, known, isSingle)
  local strays, ok = SongbookText.strays(entry, isSingle), true
  for index = 1, #strays do
    local stray = strays[index]
    local name = stray.key or stray.text or ''
    if not known or not known[Names.key(name)] then
      report(stray.line, Text('SongbookMisplaced', { inside = entry.key, key = name }))
      ok = false
    end
  end
  return ok
end

---Whether an entry is one value and nothing else.
---@param entry S3maphoreSongbookEntry
---@param report S3maphoreSongbookReport
---@return boolean ok
function SongbookConditions.isSingle(entry, report) return noOthers(entry, report, nil, true) end

SongbookConditions.noOthers = noOthers
SongbookConditions.refuse = refuse

---The names an entry lists. One that the game has nothing for is kept, since the mod it is from may
---not be installed, unless there can be no others.
---@param entry S3maphoreSongbookEntry
---@param spec S3maphoreConditionSpec
---@param report S3maphoreSongbookReport
---@return string[]?
local function namesOf(entry, spec, report)
  local values = SongbookText.values(entry, WholeNames[spec.here] and 'commas' or nil)
  local first = entry.entries[1]
  local isEmpty = entry.list or first and first.isItem and first.list
  if #values == 0 and not isEmpty then return refuse(entry, report, 'SongbookTakesNames') end

  local result, ok = {}, true
  for index = 1, #values do
    local value = values[index]
    local found, accepted = Names.find(spec, value.text)
    if not found then
      report(
        value.line,
        Text(accepted and 'SongbookUnknownNameOf' or 'SongbookUnknownName', {
          accepted = accepted,
          key = entry.key,
          value = value.text,
        })
      )
      if spec.closed or spec.choices then ok = false end
      found = { value.text }
    end
    for position = 1, #found do
      result[#result + 1] = found[position]
    end
  end
  return ok and result or nil
end

---@param range S3maphoreSongbookRange
---@return S3maphoreSongbookRange
local function whole(range)
  if range.minOpen then range.min = MathFloor(range.min) + 1 end
  if range.maxOpen then range.max = MathCeil(range.max) - 1 end
  range.minOpen, range.maxOpen = nil, nil
  return range
end

---Names with a range each: a line for each of them under the key, or one on the line of the key.
---@param entry S3maphoreSongbookEntry
---@param known table<string, true> Keys that are not names.
---@return S3maphoreSongbookEntry[]
local function rows(entry, known)
  local result = {}
  local values = SongbookText.values(entry)
  for index = 1, #values do
    local value = values[index]
    local row = { entries = {}, key = value.text, line = value.line }
    -- The name ends where the rest can be read as an amount.
    local finish = not value.quoted and StrFind(value.text, '%s')
    while finish do
      local amount = StrSub(value.text, finish + 1)
      if Amount.range(amount) then
        row.key, row.text = StrMatch(StrSub(value.text, 1, finish - 1), '^(.-)%s*:?$'), amount
        break
      end
      finish = StrFind(value.text, '%s', finish + 1)
    end
    result[index] = row
  end
  local children = SongbookText.keyed(entry)
  for index = 1, #children do
    if not known[Names.key(children[index].key)] then result[#result + 1] = children[index] end
  end
  return result
end

---@param row S3maphoreSongbookEntry
---@param report S3maphoreSongbookReport
---@param takes string
---@param isWhole boolean
---@return S3maphoreSongbookRange?
local function rangeOf(row, report, takes, isWhole)
  if not SongbookConditions.isSingle(row, report) then return end
  local range = Amount.range(row.text or '')
  if range and isWhole then range = whole(range) end
  if not range or range.minOpen or range.maxOpen then return refuse(row, report, takes) end
  return range
end

---How much of something is left. It is next to never exactly half, so that is said to be a mistake.
---@param range S3maphoreSongbookRange
---@param entry S3maphoreSongbookEntry
---@param report S3maphoreSongbookReport
---@return S3maphoreSongbookRange
local function shareOf(range, entry, report)
  range = Amount.shares(range)
  if range.min and range.min == range.max and range.min > 0 and range.min < 1 then
    local value = Amount.written(range.min, true)
    report(entry.line, Text('SongbookExactShare', { key = entry.key, value = value }))
  end
  return range
end

---What each kind of argument is written as. One that is not here is a list of names. Those that also
---return true return several arguments, of which any will do.
---@type table<string, fun(entry: S3maphoreSongbookEntry, spec: S3maphoreConditionSpec, report: S3maphoreSongbookReport, known: table<string, true>): any, boolean?>
local Arguments = {
  count = function(entry, _, report, known)
    local given, result = rows(entry, known), {}
    if #given == 0 then return refuse(entry, report, 'SongbookTakesCounts') end
    for index = 1, #given do
      local row = given[index]
      local found, accepted = Names.find(ObjectTypes, row.key)
      if not found then
        return report(
          row.line,
          Text('SongbookUnknownNameOf', { accepted = accepted, key = entry.key, value = row.key })
        )
      end
      local range = row.text and rangeOf(row, report, 'SongbookTakesRange', true)
      if row.text and not range then return end
      range = range or { min = 1 }
      result[index] = { max = range.max, min = range.min, type = found[1] }
    end
    return result, true
  end,

  grids = function(entry, _, report)
    local values, result = SongbookText.values(entry, 'all'), {}
    if entry.list and #entry.list > 0 then return refuse(entry, report, 'SongbookTakesSquares') end
    for index = 1, #values do
      local value = values[index]
      local x, y = StrMatch(value.text, '^%(?%s*([+-]?%d+)%s*[,%s]%s*([+-]?%d+)%s*%)?$')
      if not x then return refuse(entryOf(entry, value), report, 'SongbookTakesSquares') end
      result[index] = { x = ToNumber(x), y = ToNumber(y) }
    end
    if #result == 0 and not entry.list then return refuse(entry, report, 'SongbookTakesSquares') end
    return result
  end,

  level = function(entry, _, report)
    if not SongbookConditions.isSingle(entry, report) then return end
    local text = StrLower(entry.text or '')
    local times = StrMatch(text, '^(.-)%s*times%f[%A].*$')
    local levels = times or StrMatch(text, '^(.-)%s*levels?%f[%A].*$') or text
    local range = Amount.range(levels)
    if not range then return refuse(entry, report, 'SongbookTakesLevels') end
    if not times then range = whole(range) end
    return { max = range.max, min = range.min, mode = times and 'relative' or 'absolute' }
  end,

  objects = function(entry, spec, report, known)
    local values = SongbookText.values(entry)
    -- The name of a kind of building is never the ID of an object.
    local isTileset = #values > 0
    for index = 1, #values do
      isTileset = isTileset and Names.find(Tilesets, values[index].text) ~= nil
    end

    local children = SongbookText.keyed(entry)
    for index = 1, #children do
      local child = children[index]
      if Tileset[Names.key(child.key)] then
        if #values > 0 then
          return report(
            child.line,
            Text('SongbookMisplaced', { inside = entry.key, key = child.key })
          )
        end
        values, isTileset = SongbookText.values(child), true
        known[Names.key(child.key)] = true
        if #values == 0 then return refuse(child, report, 'SongbookTakesNames') end
        if not noOthers(child, report) then return end
      end
    end
    if not isTileset then return namesOf(entry, spec, report) end

    local result = {}
    for index = 1, #values do
      local value = values[index]
      local found, accepted = Names.find(Tilesets, value.text)
      if not found then
        return report(
          value.line,
          Text('SongbookUnknownNameOf', {
            accepted = accepted,
            key = entry.key,
            value = value.text,
          })
        )
      end
      result[index] = { tileset = found[1] }
    end
    return result, true
  end,

  patterns = function(entry, spec, report, known)
    local allowed = namesOf(entry, spec, report)
    ---@type string[]?
    local disallowed = {}
    local children = SongbookText.keyed(entry)
    for index = 1, #children do
      local child = children[index]
      if ButNot[Names.key(child.key)] then
        known[Names.key(child.key)] = true
        disallowed = namesOf(child, spec, report)
        if not disallowed or not noOthers(child, report) then return end
      end
    end
    return allowed and { allowed = allowed, disallowed = disallowed }
  end,

  ranges = function(entry, spec, report, known)
    local given, result = rows(entry, known), {}
    if #given == 0 and not entry.list then
      return refuse(entry, report, 'SongbookTakesNamedRanges')
    end
    for index = 1, #given do
      local row = given[index]
      ---@type S3maphoreSongbookRange?
      local range = { min = spec.options ~= 'Faction' and 1 or nil }
      if row.text or row.indent then
        range = rangeOf(row, report, 'SongbookTakesRange', WholeNumbers[spec.options] == true)
      end
      if not range then return end

      local found, accepted = Names.find(spec, row.key)
      if not found then
        report(
          row.line,
          Text(accepted and 'SongbookUnknownNameOf' or 'SongbookUnknownName', {
            accepted = accepted,
            key = entry.key,
            value = row.key,
          })
        )
      end
      found = found or { row.key }
      for position = 1, #found do
        result[#result + 1] = { max = range.max, min = range.min, name = found[position] }
      end
    end
    return result
  end,

  stats = function(entry, _, report, known)
    local given, result = rows(entry, known), {}
    if #given == 0 and not entry.list then return refuse(entry, report, 'SongbookTakesStats') end
    for index = 1, #given do
      local row = given[index]
      local stat = EnemyStats[StrLower(row.key)]
      if not stat then return refuse(row, report, 'SongbookTakesStats') end
      local range = Amount.range(row.text or '')
      if not range then return refuse(row, report, 'SongbookTakesShare') end
      if not SongbookConditions.isSingle(row, report) then return end
      range = shareOf(range, row, report)
      result[stat] = { max = range.max, min = range.min }
    end
    return result
  end,
}

---Kinds whose own lines have keys that are names, not conditions.
local TakesRows = { count = true, ranges = true, stats = true }

---The hour from 0 to 24.
---@param text string
---@return integer?
local function hourOf(text)
  if text == 'midnight' then return 0 end
  if text == 'noon' then return 12 end
  local hour, minutes, half = StrMatch(text, '^(%d%d?):?(%d*)%s*([ap]?%.?m?%.?)$')
  hour = ToNumber(hour)
  if not hour or minutes ~= '' and minutes ~= '00' then return end

  local letter = StrMatch(half, '^([ap])%.?m%.?$')
  if half ~= '' and not letter or letter and (hour < 1 or hour > 12) then return end
  if letter then hour = hour % 12 + (letter == 'p' and 12 or 0) end
  return hour <= 24 and hour or nil
end

---@param text string
---@return integer? from
---@return integer? to
local function hoursOf(text)
  text = StrMatch(StrGsub(StrLower(text), '–', '-'), '^%s*(.-)%s*$')
  local from, to = StrMatch(text, '^between%s+(.-)%s+and%s+(.+)$')
  if not from then
    from, to = StrMatch(StrMatch(text, '^from%s+(.+)$') or text, '^(.-)%s+to%s+(.+)$')
  end
  if not from then
    from, to = StrMatch(text, '^(.-)%s*%-%s*(.+)$')
  end
  if from then return hourOf(from), hourOf(to) end
end

---@param nodes S3maphoreConditionNode[]
---@return S3maphoreConditionNode
local function anyOf(nodes) return #nodes == 1 and nodes[1] or PlaylistConditions.any(nodes) end

---Hours, or a part of the day.
---@param entry S3maphoreSongbookEntry
---@param spec S3maphoreConditionSpec
---@param report S3maphoreSongbookReport
---@return S3maphoreConditionNode?
local function readTime(entry, spec, report)
  local values, nodes = SongbookText.values(entry), {}
  local period = Registry.states.playlistTimeOfDay
  for index = 1, #values do
    local value = values[index]
    local from, to = hoursOf(value.text)
    local found = not from and Names.find(period, value.text)
    if from and to and from % 24 == to % 24 and from >= to then
      return report(value.line, Text('SongbookSameHours', { key = entry.key, value = value.text }))
    elseif from and to then
      nodes[index] = PlaylistConditions.rule(spec.id, from, to)
    elseif found then
      nodes[index] = PlaylistConditions.state(period.id, 'eq', found[1])
    else
      return refuse(entryOf(entry, value), report, 'SongbookTakesHours')
    end
  end
  if #nodes == 0 then return refuse(entry, report, 'SongbookTakesHours') end
  return noOthers(entry, report) and anyOf(nodes) or nil
end

---The numbers a condition takes besides what it is about, such as a distance: each has a line under
---the key, and is what the registry says when it has none.
---@param entry S3maphoreSongbookEntry
---@param spec S3maphoreConditionSpec
---@param report S3maphoreSongbookReport
---@return table<string, number>? values By the kind of argument.
---@return table<string, true> known The keys of those lines.
local function numbersOf(entry, spec, report)
  local result, known = {}, {}
  for kind, default in Next, spec.defaults or {} do
    result[kind], known[Names.key(kind)] = default, true
  end

  ---@param kind string
  ---@param given S3maphoreSongbookEntry
  ---@return boolean ok
  local function take(kind, given)
    local range = Amount.range(given.text or '')
    if not range or not range.min or range.min ~= range.max then
      refuse(given, report, 'SongbookTakesNumber')
      return false
    end
    result[kind] = (range.isPercent or spec.defaults[kind] <= 1) and Amount.shares(range).min
      or range.min
    return SongbookConditions.isSingle(given, report)
  end

  local children = SongbookText.keyed(entry)
  for kind in Next, spec.defaults or {} do
    for index = 1, #children do
      if Names.key(children[index].key) == Names.key(kind) then
        if not take(kind, children[index]) then return nil, known end
      end
    end
  end

  -- When all it takes is numbers, the first is what is after the colon.
  local first = spec.arguments[1]
  if result[first] and entry.text then
    local given = { entries = {}, key = entry.key, line = entry.line, text = entry.text }
    if not take(first, given) then return nil, known end
  end
  return result, known
end

---@param entry S3maphoreSongbookEntry
---@param spec S3maphoreConditionSpec
---@param report S3maphoreSongbookReport
---@return S3maphoreConditionNode?
local function readRule(entry, spec, report)
  local kinds = spec.arguments
  if #kinds == 0 then
    if not SongbookConditions.isSingle(entry, report) then return end
    local value = entry.text and SongbookConditions.yesNo(entry.text)
    if value == nil then return refuse(entry, report, 'SongbookTakesYesNo') end
    local rule = PlaylistConditions.rule(spec.id)
    return value and rule or PlaylistConditions.not_(rule)
  end
  if kinds[1] == 'hour' then return readTime(entry, spec, report) end

  local numbers, known = numbersOf(entry, spec, report)
  if not numbers then return end

  ---@type any[]
  local arguments = {}
  ---@type { index: integer, values: any[] }?
  local several
  for index = 1, #kinds do
    local kind = kinds[index]
    if numbers[kind] then
      arguments[index] = numbers[kind]
    else
      local read = Arguments[kind] or namesOf
      local value, isSeveral = read(entry, spec, report, known)
      if value == nil then return end
      if isSeveral then several = { index = index, values = value } end
      arguments[index] = value
    end
  end
  if not TakesRows[kinds[1]] and not noOthers(entry, report, known) then return end

  local nodes = {}
  for index = 1, several and #several.values or 1 do
    if several then arguments[several.index] = several.values[index] end
    ---@type boolean, any
    local ok, node = PCall(PlaylistConditions.rule, spec.id, unpack(arguments))
    if not ok then
      local problem = StrMatch(node, '^Playlist condition [^:]*: (.*)$') or node
      return report(entry.line, Text('SongbookRefused', { key = entry.key, problem = problem }))
    end
    nodes[index] = node
  end
  return anyOf(nodes)
end

---@param entry S3maphoreSongbookEntry
---@param spec S3maphoreConditionSpec
---@param report S3maphoreSongbookReport
---@return S3maphoreConditionNode?
local function readState(entry, spec, report)
  if not noOthers(entry, report, nil, spec.valueType ~= 'string') then return end
  if spec.valueType == 'boolean' then
    local value = entry.text and SongbookConditions.yesNo(entry.text)
    if value == nil then return refuse(entry, report, 'SongbookTakesYesNo') end
    return PlaylistConditions.state(spec.id, 'eq', value)
  end

  if spec.valueType == 'number' then
    local range = Amount.range(entry.text or '')
    if not range or not range.min and not range.max then
      return refuse(entry, report, spec.percent and 'SongbookTakesShare' or 'SongbookTakesRange')
    end
    if spec.percent then range = shareOf(range, entry, report) end
    if range.min == range.max then return PlaylistConditions.state(spec.id, 'eq', range.min) end

    local nodes = {}
    if range.min then
      nodes[1] = PlaylistConditions.state(spec.id, range.minOpen and 'gt' or 'ge', range.min)
    end
    if range.max then
      nodes[#nodes + 1] =
        PlaylistConditions.state(spec.id, range.maxOpen and 'lt' or 'le', range.max)
    end
    return #nodes == 1 and nodes[1] or PlaylistConditions.all(nodes)
  end

  local values, nodes = namesOf(entry, spec, report), {}
  if not values then return end
  for index = 1, #values do
    nodes[index] = PlaylistConditions.state(spec.id, 'eq', values[index])
  end
  return anyOf(nodes)
end

---Whether a condition asks for the one place, region, weather or the like the player is in.
---@param node S3maphoreConditionNode
---@return boolean
local function isExclusive(node)
  local spec = Registry.rules[node.id]
  if spec then return SingleHere[spec.here] == true and spec.arguments[1] ~= 'patterns' end
  spec = Registry.states[node.id]
  return spec ~= nil and spec.valueType == 'string' and node.op == 'eq'
end

---Whether no hour is part of both of two times.
---@param left S3maphoreConditionNode
---@param right S3maphoreConditionNode
---@return boolean
local function areApart(left, right)
  ---@param node S3maphoreConditionNode
  ---@param hour integer
  ---@return boolean
  local function has(node, hour)
    local from, to = node.args[1], node.args[2]
    if from > to then return hour >= from or hour < to end
    return hour >= from and hour < to
  end
  for hour = 0, 23 do
    if has(left, hour) and has(right, hour) then return false end
  end
  return true
end

---Everything of a group at once. Two regions on lines of their own are said to be a mistake: the
---player is never in both.
---@param children S3maphoreConditionNode[]
---@param entry S3maphoreSongbookEntry
---@param report S3maphoreSongbookReport
---@return S3maphoreConditionNode
local function allOf(children, entry, report)
  local seen = {}
  for index = 1, #children do
    local node = children[index]
    local isTime = node.id == 'timeOfDay'
    if node.id and (isTime or isExclusive(node)) then
      local other = seen[node.id]
      if other and (not isTime or areApart(other, node)) then
        local spec = Registry.rules[node.id] or Registry.states[node.id]
        report(entry.line, Text('SongbookBoth', { key = Names.condition(spec) }))
      end
      seen[node.id] = node
    end
  end
  return PlaylistConditions.all(children)
end

---The group with nothing in it that is always true, or the one that never is.
---@param entry S3maphoreSongbookEntry
---@return S3maphoreConditionNode?
local function readConstant(entry)
  local text = #entry.entries == 0 and StrLower(entry.text or '')
  if text == 'always' then return PlaylistConditions.all {} end
  if text == 'never' then return PlaylistConditions.any {} end
end

---@param entry S3maphoreSongbookEntry
---@param report S3maphoreSongbookReport
---@return S3maphoreConditionNode?
local function readCondition(entry, report)
  local key = Names.key(entry.key)
  if AllOf[key] or AnyOf[key] or NoneOf[key] then
    local constant = readConstant(entry)
    local children = constant and { constant } or SongbookConditions.readGroup(entry, report)
    if not children then return end
    if constant and not NoneOf[key] then return constant end
    if AllOf[key] then return allOf(children, entry, report) end
    if AnyOf[key] then return PlaylistConditions.any(children) end
    return PlaylistConditions.not_(anyOf(children))
  end

  local opposite = entry.text and not entry.quoted and StrMatch(entry.text, '^[Nn][Oo][Tt]%s+(.+)$')
  if opposite then
    local node = readCondition(
      { entries = entry.entries, key = entry.key, line = entry.line, text = opposite },
      report
    )
    if node and node.kind == 'state' and node.op == 'eq' then
      return PlaylistConditions.state(node.id, 'ne', node.value)
    end
    return node and PlaylistConditions.not_(node)
  end

  if Tileset[key] then
    local object = { entries = { entry }, key = entry.key, line = entry.line }
    return readRule(object, Registry.rules.objectExact, report)
  end

  local spec, isOpposite = Names.findCondition(entry.key)
  if not spec then
    local names = Names.conditions()
    local guesses = Names.guess(entry.key, names)
    return report(
      entry.line,
      guesses and Text('SongbookUnknownConditionLike', { guesses = guesses, key = entry.key })
        or Text('SongbookUnknownCondition', { accepted = Names.listed(names), key = entry.key })
    )
  end

  if spec.kind == 'rule' then return readRule(entry, spec, report) end
  local node = readState(entry, spec, report)
  if node and isOpposite then return PlaylistConditions.state(spec.id, 'eq', not node.value) end
  return node
end

---Everything in a group. All mistakes in it are reported, and with any it has no conditions.
---@param entry S3maphoreSongbookEntry
---@param report S3maphoreSongbookReport
---@return S3maphoreConditionNode[]?
function SongbookConditions.readGroup(entry, report)
  local result, ok = {}, true

  ---@param node S3maphoreConditionNode?
  ---@return nil
  local function add(node)
    if node then
      result[#result + 1] = node
    else
      ok = false
    end
  end

  ---A condition that is only named, such as "in combat".
  ---@param value S3maphoreSongbookValue
  ---@return nil
  local function addNamed(value)
    local name = StrMatch(value.text, '^[Nn][Oo][Tt]%s+(.+)$')
    add(readCondition({
      entries = {},
      key = name or value.text,
      line = value.line,
      text = Names.isYesNo(name or value.text) and (name and 'no' or 'yes') or nil,
    }, report))
  end

  local named = SongbookText.values {
    entries = {},
    line = entry.line,
    list = entry.list,
    text = entry.text,
  }
  for index = 1, #named do
    addNamed(named[index])
  end

  for index = 1, #entry.entries do
    local child = entry.entries[index]
    if child.key then
      add(readCondition(child, report))
    elseif #child.entries > 0 then
      local parts =
        SongbookConditions.readGroup({ entries = child.entries, line = child.line }, report)
      add(parts and (#parts == 1 and parts[1] or allOf(parts, child, report)))
    else
      local values = SongbookText.values(child)
      for position = 1, #values do
        addNamed(values[position])
      end
    end
  end

  if ok and #result == 0 then return refuse(entry, report, 'SongbookTakesConditions') end
  return ok and result or nil
end

---@param entry S3maphoreSongbookEntry What is under When.
---@param report S3maphoreSongbookReport
---@return S3maphoreConditionNode?
function SongbookConditions.read(entry, report)
  local constant = readConstant(entry)
  if constant then return constant end
  local children = SongbookConditions.readGroup(entry, report)
  if not children then return end
  return #children == 1 and children[1] or allOf(children, entry, report)
end

return SongbookConditions
