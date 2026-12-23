local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_playlist_conditions%.lua$' or '.'
package.path = root
  .. '/content/s3maphore/00 Core/?.lua;'
  .. root
  .. '/content/s3maphore/00 Core/?/init.lua;'
  .. root
  .. '/tests/?.lua;'
  .. package.path
package.loaded['openmw.types'] = require 'support.recordStores'()
package.loaded['openmw.core'] = { l10n = require('support.l10n').l10n }

local function watcher()
  return { watch = function() end }
end
package.preload['scripts.s3.music.globalVariables'] = watcher
package.preload['scripts.s3.music.killCountWatcher'] = watcher

local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local ConditionRegistry = PlaylistConditions.registry

local function assertError(fn, text)
  local ok, err = pcall(fn)
  assert(not ok, 'expected failure')
  if text then assert(tostring(err):find(text, 1, true), tostring(err)) end
end

local function loadCode(code, environment)
  local chunk, err = loadstring(code)
  assert(chunk, err)
  setfenv(chunk, environment)
  return chunk
end

local function hasOnlyPlainTables(value, seen)
  if type(value) ~= 'table' then return true end
  seen = seen or {}
  assert(not seen[value], 'serialized AST contains a shared table reference')
  seen[value] = true
  assert(getmetatable(value) == nil, 'serialized AST leaked a metatable')
  for key, child in pairs(value) do
    assert(type(key) == 'string' or type(key) == 'number', 'serialized AST key is not primitive')
    hasOnlyPlainTables(child, seen)
  end
  return true
end

local exteriorCondition = PlaylistConditions.state('cellIsExterior', 'eq', true)
local combatCondition = PlaylistConditions.state('isInCombat', 'eq', true)
local tree = PlaylistConditions.all {
  exteriorCondition,
  PlaylistConditions.any { combatCondition, PlaylistConditions.not_(exteriorCondition) },
}
local loaded = PlaylistConditions.deserialize(PlaylistConditions.serialize(tree))
assert(tree == loaded)
assert(tree ~= PlaylistConditions.any { exteriorCondition, combatCondition })
assert(
  PlaylistConditions.all { exteriorCondition, combatCondition }
    ~= PlaylistConditions.all { combatCondition, exteriorCondition }
)
assert(PlaylistConditions.clone(tree) == tree)
assert(
  PlaylistConditions.compile(PlaylistConditions.all {}, { state = {}, rules = {} }, loadCode)()
    == true
)
assert(
  PlaylistConditions.compile(PlaylistConditions.any {}, { state = {}, rules = {} }, loadCode)()
    == false
)
hasOnlyPlainTables(PlaylistConditions.serialize(tree))

local escapedValue = table.concat {
  'quote " slash \\ comma, newline',
  string.char(10),
  'tab',
  string.char(9),
  'nul',
  string.char(0),
  'controls',
  string.char(1, 31),
}
local escapedLiteral = PlaylistConditions.literal(escapedValue)
local escapedChunk = assert(loadstring('return ' .. escapedLiteral))
assert(escapedChunk() == escapedValue, 'literal escaping did not round-trip')
local escapedNames
local escapedPlayback = {
  state = {},
  rules = {
    cellNameExact = function(names)
      escapedNames = names
      return true
    end,
  },
}
assert(
  PlaylistConditions.compile(
    PlaylistConditions.rule('cellNameExact', { escapedValue }),
    escapedPlayback,
    loadCode
  )() == true
)
assert(escapedNames[escapedValue] == true, 'escaped name was not passed through compilation')

assertError(function() PlaylistConditions.validate { kind = 'wat' } end, 'unknown kind')
assertError(function() PlaylistConditions.validate { kind = 'not' } end, 'child')
assertError(
  function() PlaylistConditions.validate { kind = 'not', child = exteriorCondition, extra = true } end,
  'unexpected field'
)
assertError(
  function()
    PlaylistConditions.validate { kind = 'state', id = 'cellIsExterior', op = 'lt', value = true }
  end,
  'unsupported'
)
assertError(
  function() PlaylistConditions.validate { kind = 'state', id = 'missing', op = 'eq', value = true } end,
  'unknown state'
)
assertError(
  function()
    PlaylistConditions.validate { kind = 'state', id = 'objectCount', op = 'eq', value = true }
  end,
  'expected number'
)
assertError(
  function() PlaylistConditions.validate { kind = 'rule', id = 'timeOfDay', args = { 25, 1 } } end,
  'hour'
)
assertError(
  function()
    PlaylistConditions.validate { kind = 'rule', id = 'cellNameExact', args = { { 'x' }, 'extra' } }
  end,
  'wrong argument count'
)
assertError(
  function() PlaylistConditions.deserialize { version = 2, root = exteriorCondition } end,
  'version'
)
assertError(
  function()
    PlaylistConditions.validate {
      kind = 'rule',
      id = 'cellNameExact',
      args = { { [1] = 'x', [3] = 'y' } },
    }
  end,
  'sparse'
)
local cyclic = { kind = 'not' }
cyclic.child = cyclic
assertError(function() PlaylistConditions.validate(cyclic) end, 'cycle')
local deep = PlaylistConditions.state('cellIsExterior', 'eq', true)
for depth = 1, PlaylistConditions.MAX_DEPTH do
  deep = { kind = 'not', child = deep }
end
assertError(function() PlaylistConditions.validate(deep) end, 'tree limit')

local environment = {
  Playback = {
    state = { cellIsExterior = nil, isInCombat = false },
    rules = {},
  },
}
local Samples = {
  count = { max = 3, min = 1, type = 'Door' },
  distance = 2000,
  grids = { { x = -2, y = 3 } },
  hour = 0,
  level = { max = 5, min = 0, mode = 'absolute' },
  objects = { tileset = 'Cave' },
  patterns = { allowed = { 'x' }, disallowed = {} },
  people = 5,
  share = 0.5,
  ranges = { { min = 1, name = 'Hlaalu' } },
  stats = { health = { max = 0.5 } },
}
local calls = {}
for ruleId, ruleSpec in pairs(ConditionRegistry.rules) do
  environment.Playback.rules[ruleId] = function(...)
    calls[ruleId] = { ... }
    return true
  end
  local args = {}
  for argumentIndex = 1, #ruleSpec.arguments do
    local kind = ruleSpec.arguments[argumentIndex]
    args[argumentIndex] = Samples[kind] or { 'X' }
  end
  local leaf = PlaylistConditions.rule(ruleId, unpack(args))
  local callback = PlaylistConditions.compile(leaf, environment.Playback, loadCode)
  assert(callback() == true, ruleId .. ' did not compile to true')
  assert(callback() == true, ruleId .. ' did not remain callable')
end
assert(calls.cellNameExact[1].x == true, 'nameSet was not emitted as a presence map')
assert(calls.combatTargetMatch[1][1] == 'x', 'lowerList was not canonicalized')
assert(calls.localMerchantType[1].X == true, 'services keep the case the rule asks for')
assert(calls.combatTargetFaction[1].hlaalu.min == 1, 'ranges were not emitted by name')
assert(calls.combatTargetLevelDifference[1].absolute.max == 5, 'level was not emitted by mode')
assert(calls.dynamicStatThreshold[1].health.max == 0.5, 'stats were not emitted')
assert(calls.exteriorGrid[1][1].x == -2, 'map squares were not emitted')
assert(
  calls.objectExact[1] == require('doc.tilesets').Cave,
  'a tileset must stay the one table rules keep their answers by'
)
assertError(
  function() PlaylistConditions.rule('objectExact', { tileset = 'Cheese' }) end,
  'unknown tileset'
)
assertError(
  function() PlaylistConditions.rule('combatTargetLevelDifference', { mode = 'sideways' }) end,
  'absolute or relative'
)

-- A range is a number or its two ends, and nothing else goes unnoticed.
local Ranges = require('scripts.s3.music.playlistConditions.when').globalVariable
assert(
  PlaylistConditions.equals(Ranges { Mood = 3 }, Ranges { mood = { max = 3, min = 3 } }),
  'a plain number is both ends'
)
assertError(function() Ranges { Mood = 'three' } end, '"Mood" must be a number')
assertError(function() Ranges { Mood = true } end, '"Mood" must be a number')
assertError(function() Ranges { Mood = { mim = 3 } } end, 'not "mim"')
assertError(function() Ranges { Mood = { min = 5, max = 3 } } end, 'above its max')
assertError(function() Ranges { Mood = { min = '3' } } end, 'The min of "Mood" must be a number')
assertError(function() Ranges { 'Mood' } end, 'such as { ["Mood"] = 1 }')
assertError(function() Ranges { 3, Mood = 4 } end, 'Each name needs its number')
assertError(function() Ranges('Mood', 3) end, 'such as { Name = 1 }')

-- What a playlist file writes with When is the same tree, in whichever way its names are listed.
local When = require 'scripts.s3.music.playlistConditions.when'
local written = When.all {
  When.isInCombat(false),
  When.isNot(When.region { ['west gash region'] = true, ['ashlands region'] = true }),
  When.cellNameMatch { allowed = { 'mine' } },
  When.objectExact(require('doc.tilesets').Cave),
  When.normalizedHealth('<', 0.5),
  When.combatTargetLevelDifference { relative = { min = 2 } },
}
assert(PlaylistConditions.equals(
  written,
  PlaylistConditions.all {
    PlaylistConditions.state('isInCombat', 'eq', false),
    PlaylistConditions.not_(
      PlaylistConditions.rule('region', { 'ashlands region', 'west gash region' })
    ),
    PlaylistConditions.rule('cellNameMatch', { allowed = { 'mine' }, disallowed = {} }),
    PlaylistConditions.rule('objectExact', { tileset = 'Cave' }),
    PlaylistConditions.state('normalizedHealth', 'lt', 0.5),
    PlaylistConditions.rule('combatTargetLevelDifference', { min = 2, mode = 'relative' }),
  }
))
assert(
  PlaylistConditions.equals(
    loadCode(
      'return ' .. PlaylistConditions.source(written),
      { Tilesets = require 'doc.tilesets', When = When }
    )(),
    written
  ),
  'what is written out does not read back the same'
)
assertError(function() return When.cheese end, 'no condition named "cheese"')
assertError(function() When.region { ['x'] = false } end, 'must be true')
assertError(function() When.normalizedHealth('under', 1) end, 'cannot compare')

-- The window can list a name twice: any of its ranges counts.
local twice = PlaylistConditions.rule('globalVariable', {
  { max = 1, min = 1, name = 'mood' },
  { min = 2, name = 'danger' },
  { max = 5, min = 5, name = 'mood' },
})
assert(
  PlaylistConditions.equals(
    loadCode('return ' .. PlaylistConditions.source(twice), { When = When })(),
    When.any {
      When.globalVariable { danger = { min = 2 }, mood = 1 },
      When.globalVariable { mood = 5 },
    }
  )
)
local asked = {}
environment.Playback.rules.globalVariable = function(ranges)
  asked[#asked + 1] = ranges
  return ranges.mood.min == 5
end
assert(PlaylistConditions.compile(twice, environment.Playback, loadCode)() == true)
assert(#asked == 2 and asked[1].mood.max == 1 and asked[1].danger.min == 2)

-- The playlist's own check is asked like any other rule.
local answer = false
local around = PlaylistConditions.compile(
  PlaylistConditions.not_(PlaylistConditions.own()),
  environment.Playback,
  loadCode,
  function() return answer end
)
assert(around() == true, 'the own check was not asked')
answer = true
assert(around() == false, 'the own check was asked only once')

-- A rule that needs something looked up beforehand hears of its arguments, however deep it is.
local Preparers = require 'scripts.s3.music.playlistConditions.preparers'
local prepared = {}
function Preparers.cellNameExact(names) prepared[#prepared + 1] = names[1] end
PlaylistConditions.compile(
  PlaylistConditions.any {
    PlaylistConditions.rule('cellNameExact', { 'Balmora' }),
    PlaylistConditions.not_(PlaylistConditions.rule('cellNameExact', { 'Vivec' })),
  },
  environment.Playback,
  loadCode
)
Preparers.cellNameExact = nil
assert(table.concat(prepared, ' ') == 'balmora vivec', 'rules are prepared when compiled')

local stateCallback = PlaylistConditions.compile(
  PlaylistConditions.state('cellIsExterior', 'ne', true),
  environment.Playback,
  loadCode
)
assert(stateCallback() == true, 'ne should retain Lua nil semantics')
local orderingCallback = PlaylistConditions.compile(
  PlaylistConditions.state('cellWaterLevel', 'lt', 2),
  environment.Playback,
  loadCode
)
assert(orderingCallback() == false, 'ordering against nil should not match')
environment.Playback.state.cellIsExterior = true
assert(PlaylistConditions.compile(tree, environment.Playback, loadCode)() == false)
environment.Playback.state.isInCombat = true
assert(PlaylistConditions.compile(tree, environment.Playback, loadCode)() == true)

local declarations, callbackSource =
  PlaylistConditions.emit(PlaylistConditions.rule('cellNameExact', { 'Balmora', 'Seyda Neen' }))
assert(declarations:find('conditionArg1', 1, true))
assert(callbackSource:find('Playback.rules.cellNameExact', 1, true))
assert(not callbackSource:find('evaluateAst', 1, true))

for registryIndex = 1, #ConditionRegistry.ordered do
  local registryEntry = ConditionRegistry.ordered[registryIndex]
  assert(registryEntry.id and registryEntry.question)
  if registryEntry.kind == 'rule' then
    for argumentIndex = 1, #registryEntry.arguments do
      assert(registryEntry.arguments[argumentIndex])
    end
  else
    assert(registryEntry.valueType)
  end
end

print 'S3maphore playlist condition torture tests passed'
