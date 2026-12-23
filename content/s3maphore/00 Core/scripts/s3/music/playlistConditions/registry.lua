---@module 'doc.s3maphoreTypes'
---@omw-context player

---Every condition a playlist can have, in the order the editor offers them, by the question each
---answers. What each is called is in l10n/S3maphorePlaylists, under Condition_ and its ID.

local assert = assert

local ConditionRegistry = {
  ---@type table<string, S3maphoreConditionSpec>
  rules = {},
  ---@type table<string, S3maphoreConditionSpec>
  states = {},
  ---@type S3maphoreConditionSpec[]
  ordered = {},
}

local ArgumentKinds = {
  count = true,
  distance = true,
  grids = true,
  hour = true,
  level = true,
  lowerList = true,
  nameSet = true,
  objects = true,
  patterns = true,
  people = true,
  ranges = true,
  services = true,
  share = true,
  stats = true,
  stringList = true,
}
local StateKinds = { boolean = true, number = true, string = true }

---@param question string
---@param kind 'rule'|'state'
---@param specs table[]
---@return nil
local function add(question, kind, specs)
  local known = ConditionRegistry[kind == 'rule' and 'rules' or 'states']
  for index = 1, #specs do
    local spec = specs[index]
    spec.kind, spec.question, spec.arguments = kind, question, spec.arguments or {}
    assert(not ConditionRegistry.rules[spec.id] and not ConditionRegistry.states[spec.id], spec.id)
    for position = 1, #spec.arguments do
      assert(ArgumentKinds[spec.arguments[position]], spec.id)
    end
    assert(kind == 'rule' or StateKinds[spec.valueType], spec.id)

    known[spec.id] = spec
    ConditionRegistry.ordered[#ConditionRegistry.ordered + 1] = spec
  end
end

add('Where', 'rule', {
  { id = 'cellNameMatch', arguments = { 'patterns' }, here = 'place' },
  { id = 'cellNameExact', arguments = { 'nameSet' }, here = 'place', titled = true },
  { id = 'region', arguments = { 'nameSet' }, here = 'region', options = 'Region', titled = true },
})
add('Where', 'state', {
  { id = 'cellIsExterior', valueType = 'boolean' },
  { id = 'cellIsWilderness', valueType = 'boolean' },
  { id = 'cellHasHostileActors', valueType = 'boolean' },
  { id = 'areaHasHostileActors', valueType = 'boolean' },
  { id = 'cellHasWater', valueType = 'boolean' },
})
add('Where', 'rule', {
  { id = 'localMerchantType', arguments = { 'services' }, closed = true, options = 'Service' },
  { id = 'exteriorGrid', arguments = { 'grids' }, here = 'grid' },
})
-- What is around the player, see nearby/.
add('Where', 'rule', {
  {
    id = 'nearObject',
    arguments = { 'objects', 'distance' },
    defaults = { distance = 2000 },
    here = 'object',
    options = 'NearbyObject',
  },
  {
    id = 'nearObjectMatch',
    arguments = { 'patterns', 'distance' },
    defaults = { distance = 2000 },
  },
  { id = 'tilesetShare', arguments = { 'objects', 'share' }, defaults = { share = 0.5 } },
  {
    id = 'peopleNearby',
    arguments = { 'people', 'distance' },
    defaults = { distance = 1000, people = 5 },
  },
})

add('Where', 'rule', {
  {
    id = 'musicMarker',
    arguments = { 'nameSet' },
    here = 'marker',
    options = 'MusicMarker',
    titled = true,
  },
})
add('Where', 'state', { { id = 'atMarkerCenter', valueType = 'boolean' } })
add('Where', 'state', { { id = 'nearWorldMusic', valueType = 'boolean' } })

add('When', 'rule', { { id = 'timeOfDay', arguments = { 'hour', 'hour' } } })
add('When', 'state', {
  {
    id = 'playlistTimeOfDay',
    choices = { 'night', 'morning', 'afternoon', 'evening' },
    options = 'DayPeriod',
    valueType = 'string',
  },
})
add('When', 'rule', {
  {
    id = 'weatherType',
    arguments = { 'nameSet' },
    closed = true,
    here = 'weather',
    options = 'Weather',
  },
  { id = 'journal', arguments = { 'ranges' }, options = 'Quest' },
})
add('When', 'rule', {
  { id = 'globalVariable', arguments = { 'ranges' }, exact = true, options = 'GlobalVariable' },
  { id = 'killCount', arguments = { 'ranges' }, options = 'Actor' },
})

add('Fighting', 'state', { { id = 'isInCombat', valueType = 'boolean' } })
add('Fighting', 'rule', {
  { id = 'combatTargetType', arguments = { 'nameSet' }, closed = true, options = 'EnemyType' },
  { id = 'combatTargetMatch', arguments = { 'lowerList' } },
  { id = 'combatTargetExact', arguments = { 'nameSet' }, titled = true },
  { id = 'combatTargetClass', arguments = { 'nameSet' }, options = 'Class' },
  { id = 'combatTargetFaction', arguments = { 'ranges' }, options = 'Faction' },
  { id = 'fightingVampires' },
  { id = 'combatTargetLevelDifference', arguments = { 'level' } },
  { id = 'dynamicStatThreshold', arguments = { 'stats' } },
})

add('Talking', 'state', { { id = 'isTalking', valueType = 'boolean' } })
add('Talking', 'rule', {
  { id = 'talkingTo', arguments = { 'nameSet' }, options = 'Person' },
  { id = 'talkingToFaction', arguments = { 'nameSet' }, options = 'Faction' },
  { id = 'talkingToClass', arguments = { 'nameSet' }, options = 'Class' },
  { id = 'talkingToRace', arguments = { 'nameSet' }, options = 'Race' },
})

add('You', 'state', {
  { id = 'normalizedHealth', percent = true, valueType = 'number' },
  { id = 'normalizedMagicka', percent = true, valueType = 'number' },
  { id = 'normalizedFatigue', percent = true, valueType = 'number' },
  {
    id = 'movementMode',
    choices = { 'standing', 'walking', 'running', 'sneaking', 'swimming', 'flying' },
    options = 'Movement',
    valueType = 'string',
  },
  {
    id = 'selectedSpellSchool',
    choices = {
      'alteration',
      'conjuration',
      'destruction',
      'illusion',
      'mysticism',
      'restoration',
    },
    options = 'SpellSchool',
    valueType = 'string',
  },
  { id = 'isExploring', valueType = 'boolean' },
})

add('Modders', 'rule', {
  { id = 'objectExact', arguments = { 'objects' } },
  { id = 'typeCount', arguments = { 'count' } },
})
add('Modders', 'state', {
  { id = 'objectCount', valueType = 'number' },
  { id = 'cellWaterLevel', valueType = 'number' },
})
add('Modders', 'rule', {
  { id = 'staticContentFile', arguments = { 'nameSet' }, options = 'ContentFile' },
  { id = 'cellHasTag', arguments = { 'stringList' } },
  { id = 'cellContainsTagged', arguments = { 'stringList' } },
  { id = 'combatTargetTagged', arguments = { 'stringList' } },
  { id = 'contentTag', arguments = { 'stringList' } },
})

return ConditionRegistry
