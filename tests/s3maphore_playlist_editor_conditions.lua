---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_playlist_editor_conditions%.lua$' or '.'

package.path = table.concat({
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?/init.lua', root),
  package.path,
}, ';')

local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'

local Registry = PlaylistConditions.registry

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual)), 2)
  end
end

local combat = PlaylistConditions.state('isInCombat', 'eq', true)
local rain = PlaylistConditions.rule('weatherType', { 'rain' })

-- Every kind of condition can be made, summarised, and has fields that store what they show.
for index = 1, #Registry.ordered do
  local spec = Registry.ordered[index]
  local node = ConditionTree.newNode(spec)
  assert(ConditionTree.summary(node) ~= '', spec.id)

  local fields = ConditionTree.fields(node)
  local again = PlaylistConditions.clone(node)
  for position = 1, #fields do
    local field = fields[position]
    local value = field.value
    if field.kind == 'text' then value = assert(field.parse(tostring(value))) end
    field.store(again, value)
  end
  assert(PlaylistConditions.equals(PlaylistConditions.validate(again), node), spec.id)
end

-- Edits leave the tree they were given alone.
local start = PlaylistConditions.all { combat }
local added, addedPath = ConditionTree.add(start, {}, rain)
assertEqual(#start.children, 1, 'adding changed the original')
assertEqual(#added.children, 2, 'adding to a group')
assertEqual(ConditionTree.key(addedPath), '2', 'path of what was added')
assertEqual(ConditionTree.at(added, addedPath).id, 'weatherType', 'what was added')

local wrapped, wrappedPath = ConditionTree.add(combat, {}, rain)
assertEqual(wrapped.kind, 'and', 'adding beside a single condition makes a group')
assertEqual(ConditionTree.at(wrapped, wrappedPath).id, 'weatherType', 'beside a single condition')

-- Negating is one step there and one step back, and reads as part of the condition.
local negated = ConditionTree.negate(added, { 1 })
assertEqual(negated.children[1].kind, 'not', 'negate')
assertEqual(ConditionTree.summary(negated.children[1]), 'NOT In combat: yes', 'negated summary')
assert(PlaylistConditions.equals(ConditionTree.negate(negated, { 1 }), added), 'negate twice')

local none = PlaylistConditions.not_(PlaylistConditions.any { combat, rain })
assertEqual(ConditionTree.summary(none), 'None of these match', 'negated group')

-- Rows: a NOT shares the row of what it negates, and each group ends with a row to add to it.
local rows = ConditionTree.rows(PlaylistConditions.all { combat, none })
local shape = {}
for index = 1, #rows do
  local row = rows[index]
  shape[index] = StrFormat('%s:%s:%d', row.kind, ConditionTree.key(row.innerPath), row.depth)
end
assertEqual(
  table.concat(shape, ' '),
  'condition::0 condition:1:1 condition:2.1:1 condition:2.1.1:2 condition:2.1.2:2 add:2.1:2 add::1',
  'rows'
)
assert(rows[3].negated and ConditionTree.key(rows[3].path) == '2', 'the negated group row')
assertEqual(#ConditionTree.rows(combat), 2, 'a single condition also gets a row to add to it')

-- Removing what a NOT negates removes the NOT; removing everything leaves an empty group.
local removed = ConditionTree.remove(PlaylistConditions.all { combat, none }, { 2, 1 })
assertEqual(#removed.children, 1, 'NOT left behind')
local emptied = ConditionTree.remove(combat, {})
assert(emptied.kind == 'and' and #emptied.children == 0, 'removing the root')

local either = ConditionTree.setGroupKind(added, {}, 'or')
assert(either.kind == 'or' and #either.children == 2, 'group kind')

-- A change that is not valid is refused with a reason.
local hours = PlaylistConditions.rule('timeOfDay', 6, 18)
assertEqual(ConditionTree.summary(hours), 'Hour is from 6 up to 18', 'hours')
local refused, problem = ConditionTree.update(hours, {}, function(node) node.args[1] = 99 end)
assert(refused == nil and problem and problem:find 'hour', 'an impossible hour was stored')
local hourField = ConditionTree.fields(hours)[1]
assert(select(2, hourField.parse 'noon'), 'an hour that is not a number has no problem')
assert(select(2, hourField.parse '6.5'), 'half an hour has no problem')
assertEqual(hourField.parse '7', 7, 'hour')

-- Lists keep what was typed until it is stored, then drop blanks.
local weather = ConditionTree.fields(rain)[1]
local stored = assert(
  ConditionTree.update(rain, {}, function(node) weather.store(node, { ' Rain ', '', 'ash' }) end)
)
assertEqual(ConditionTree.summary(stored), 'Weather is: rain, ash', 'list values')
local many = PlaylistConditions.rule('region', { 'a', 'b', 'c', 'd', 'e' })
assertEqual(ConditionTree.summary(many), 'Region is: a, b, c and 2 more', 'long list')

-- A comparison the editor would not write reads the same and is stored the plain way.
local outside = PlaylistConditions.state('cellIsExterior', 'ne', false)
assertEqual(ConditionTree.summary(outside), 'Cell is exterior: yes', 'double negative')
assertEqual(ConditionTree.fields(outside)[1].value, true, 'double negative field')

-- A value that is not on the list of choices is offered, not replaced.
local odd = PlaylistConditions.state('movementMode', 'eq', 'levitating')
assertEqual(ConditionTree.fields(odd)[2].choices[1], 'levitating', 'unknown choice')

print 'S3maphore playlist editor condition tests passed'
