---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_playlist_editor_conditions%.lua$' or '.'

package.path = table.concat({
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?/init.lua', root),
  StrFormat('%s/tests/?.lua', root),
  package.path,
}, ';')

local function records(...)
  local result = { ... }
  for index = 1, #result do
    result[result[index].id] = result[index]
  end
  return result
end

local globalEvents = {}
package.loaded['openmw.core'] = {
  sendGlobalEvent = function(name, data)
    globalEvents[#globalEvents + 1] = { name = name, data = data }
  end,
  contentFiles = { list = { 'Morrowind.esm' } },
  dialogue = { journal = { records = records { id = 'a1_1', questName = 'Report to Caius' } } },
  factions = { records = records { id = 'hlaalu', name = 'Great House Hlaalu' } },
  l10n = require('support.l10n').l10n,
  regions = {
    records = records(
      { id = 'west gash region', name = 'West Gash' },
      { id = 'ashlands region', name = 'Ashlands' }
    ),
  },
  weather = { records = records { id = 'rain', recordId = 'rain', name = 'Rain' } },
}
package.loaded['openmw.self'] = { object = 'player object' }
package.loaded['openmw.types'] = require 'support.recordStores' {
  Activator = { { id = 'active_shrine', name = 'Shrine' } },
  Creature = { { id = 'mudcrab', name = 'Mudcrab' } },
  NPC = { { id = 'caius cosades', name = 'Caius Cosades' } },
  Static = { 'ex_dae_azura', 'in_dwrv_wall00' },
}
package.loaded['openmw.types'].NPC.classes = { records = records { id = 'guard', name = 'Guard' } }
local PlaylistState = { cellId = 'balmora, guild of mages', cellName = 'balmora, guild of mages' }
package.loaded['scripts.s3.music.playlistState'] = PlaylistState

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
    if field.kind == 'text' then
      local reason
      value, reason = field.parse(value == nil and '' or tostring(value))
      assert(reason == nil, reason)
    end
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
assertEqual(ConditionTree.summary(negated.children[1]), 'You are not fighting', 'negated summary')
assert(PlaylistConditions.equals(ConditionTree.negate(negated, { 1 }), added), 'negate twice')

local none = PlaylistConditions.not_(PlaylistConditions.any { combat, rain })
assertEqual(ConditionTree.summary(none), 'None of these are true', 'negated group')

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
assertEqual(ConditionTree.summary(hours), 'The hour is from 6 up to 18', 'hours')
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
assertEqual(ConditionTree.summary(stored), 'The weather is Rain or ash', 'list values')
local many = PlaylistConditions.rule('region', { 'a', 'b', 'c', 'd', 'e' })
assertEqual(ConditionTree.summary(many), 'The region is A, B, C and 2 more', 'long list')

-- A comparison the editor would not write reads the same and is stored the plain way.
local outside = PlaylistConditions.state('cellIsExterior', 'ne', false)
assertEqual(ConditionTree.summary(outside), 'You are outdoors', 'double negative')
assertEqual(ConditionTree.fields(outside)[1].value, true, 'double negative field')

-- A value that is not on the list of choices is offered, not replaced.
local odd = PlaylistConditions.state('movementMode', 'eq', 'levitating')
assertEqual(ConditionTree.fields(odd)[2].choices[1], 'levitating', 'unknown choice')

-- What each kind of rule says, and its opposite, in words that hold for both.
local Tilesets = require 'doc.tilesets'
local When = require 'scripts.s3.music.playlistConditions.when'
local isNot = PlaylistConditions.not_

---@param node S3maphoreConditionNode
---@param expected string
---@return nil
local function says(node, expected) assertEqual(ConditionTree.summary(node), expected, node.kind) end

says(When.normalizedHealth('<', 0.5), 'Your health: less than 50%')
says(isNot(When.normalizedHealth('<', 0.5)), 'Your health: 50% or more')
says(When.cellNameExact { 'balmora', 'azura\'s coast' }, 'The place is Balmora or Azura\'s Coast')
says(isNot(When.region { 'ashlands region' }), 'The region is not Ashlands')
says(
  When.cellNameMatch { allowed = { 'mine' }, disallowed = { 'camp' } },
  'The place name contains mine, but not camp'
)

-- Why a playlist does not play says only what is wrong with the place the player is in.
local mine = When.cellNameMatch { allowed = { 'mine' }, disallowed = { 'camp', 'fort' } }
assertEqual(
  ConditionTree.whyNot(mine, 'balmora'),
  'The place name does not contain mine',
  'another place'
)
assertEqual(
  ConditionTree.whyNot(mine, 'old mine, fort'),
  'The place name contains fort',
  'a place left out'
)
assertEqual(
  ConditionTree.whyNot(When.isInCombat(), 'balmora'),
  'You are not fighting',
  'any other rule'
)

says(
  When.localMerchantType { Armor = true, Repair = true },
  'Someone here offers armor and repairs'
)
says(
  When.combatTargetFaction { hlaalu = { min = 1 } },
  'The enemy belongs to Great House Hlaalu (1 or more)'
)
says(
  When.journal { a1_1 = { max = 50, min = 10 } },
  'The quest is under way: Report to Caius (stage 10 to 50)'
)
says(
  When.combatTargetLevelDifference { absolute = { min = 5 } },
  'The enemy\'s level is yours plus 5 or more'
)
says(When.dynamicStatThreshold { health = { max = 0.25 } }, 'Every enemy has health (25% or less)')
says(When.exteriorGrid { { x = -2, y = 3 } }, 'The map square is -2, 3')
says(When.typeCount { max = 10, type = 'Door' }, 'Objects here of the kind door: 10 or less')
says(When.objectExact(Tilesets.Cave), 'The place is built from Cave pieces')
says(PlaylistConditions.own(), 'This playlist\'s own check')
says(When.nearObject({ 'ex_dae_azura' }, 2000), 'You are within 2000 units of ex_dae_azura')
says(
  isNot(When.nearObject(Tilesets.Daedric, 3000)),
  'You are not within 3000 units of Daedric pieces'
)
says(
  When.nearObjectMatch({ allowed = { 'statue' }, disallowed = { 'dae' } }, 1500),
  'You are within 1500 units of an object whose ID contains statue, but not dae'
)
says(When.tilesetShare(Tilesets.Dwemer, 0.55), 'At least 55% of this place is Dwemer pieces')
says(When.peopleNearby(5, 1000), 'At least 5 people are within 1000 units of you')
says(isNot(When.peopleNearby(1, 1000)), 'Nobody is within 1000 units of you')

-- Rules with a number have a field for it after the rest, and start with one that makes sense.
local near = ConditionTree.newNode(Registry.rules.nearObject)
assertEqual(near.args[2], 2000, 'a new rule has a distance')
local nearFields = ConditionTree.fields(near)
local distance = nearFields[#nearFields]
assertEqual(distance.key, 'distance', 'the distance comes last')
assertEqual(distance.parse '500', 500, 'distance')
for _, typed in ipairs { '', 'far', '0', '9000', '1.5' } do
  assert(select(2, distance.parse(typed)), StrFormat('"%s" is no distance', typed))
end
local share = ConditionTree.fields(ConditionTree.newNode(Registry.rules.tilesetShare))[3]
assertEqual(share.value, 50, 'a share is a percentage')
assertEqual(share.parse '40', 0.4, 'and stored as a part of one')
local crowdFields = ConditionTree.fields(When.peopleNearby(5, 1000))
assertEqual(#crowdFields, 2, 'people and distance')
assertEqual(crowdFields[1].parse '12', 12, 'people')
assertEqual(
  select(2, crowdFields[1].parse '2000'),
  'Enter a whole number from 1 to 1000.',
  'more people than there are'
)

assertEqual(nearFields[1].labels.Daedric, 'Daedric', 'a tileset that is there')
assertEqual(nearFields[1].labels.Ice, 'Ice (not installed)', 'and one that is not')

-- An ID that nothing has is stored all the same, with a word about it.
local objects = nearFields[2]
assertEqual(objects.check { ' Ex_Dae_Azura ', '' }, nil, 'an object there is')
assertEqual(objects.check { 'ex_dae_azurra' }, 'No object has the ID ex_dae_azurra.', 'a typo')
local parts = ConditionTree.fields(ConditionTree.newNode(Registry.rules.nearObjectMatch))[1]
assertEqual(parts.check { 'SHRINE' }, nil, 'a part of an ID')
assertEqual(parts.check { 'cheese' }, 'No object has an ID with cheese.', 'a part of none')

-- What is around the player and stays there is offered, with the name it has in the game.
local Choices = require 'scripts.s3.music.playlistEditor.choices'
PlaylistState.objectsByRecord = { active_shrine = 1, ex_dae_azura = 2, fargoth = 1 }
local around = Choices.list 'NearbyObject'
assertEqual(#around, 2, 'people walk off')
assertEqual(around[1].value, 'active_shrine', 'by ID')
assertEqual(around[1].detail, 'Shrine', 'and name')
PlaylistState.objectsByRecord = { in_dwrv_wall00 = 1 }
assertEqual(Choices.list('NearbyObject')[1].value, 'in_dwrv_wall00', 'as they are now')

-- Rows of a rule keep what was typed until it is stored, and drop those without a name.
local ranks = ConditionTree.fields(When.combatTargetFaction { hlaalu = { min = 1 } })[1]
local faction = PlaylistConditions.rule('combatTargetFaction', {})
ranks.store(faction, { { name = ' Redoran ', max = 3 }, ranks.blank() })
assert(
  PlaylistConditions.equals(
    PlaylistConditions.validate(faction),
    When.combatTargetFaction { redoran = { max = 3 } }
  )
)

-- Whether a tree matches everywhere or nowhere, where its shape says so.
local everywhere, blank = PlaylistConditions.all {}, PlaylistConditions.rule('region', {})
assertEqual(ConditionTree.settled(everywhere), true, 'no rules')
assertEqual(ConditionTree.settled(PlaylistConditions.all { combat, blank }), false, 'a blank rule')
assertEqual(ConditionTree.settled(PlaylistConditions.any { combat, blank }), nil, 'one of two')
assertEqual(
  ConditionTree.settled(PlaylistConditions.any { combat, isNot(blank) }),
  true,
  'not blank'
)
assertEqual(ConditionTree.settled(PlaylistConditions.any {}), false, 'none of nothing')
assertEqual(ConditionTree.settled(When.timeOfDay(0, 24)), true, 'the whole day')
assertEqual(ConditionTree.settled(PlaylistConditions.own()), nil, 'a callback')
assertEqual(
  ConditionTree.sentence(PlaylistConditions.all { combat, rain, rain, rain, rain }),
  'You are fighting; The weather is Rain; The weather is Rain; and 2 more rules',
  'a long sentence'
)

-- Where the player is. The wilderness has a map square, and no name.
local Choices = require 'scripts.s3.music.playlistEditor.choices'
assertEqual(Choices.here 'place', 'balmora, guild of mages', 'indoors')
assertEqual(Choices.here 'grid', nil, 'no square indoors')
PlaylistState.cellId, PlaylistState.cellName = 'Esm3ExteriorCell:1:2', 'esm3exteriorcell:1:2'
PlaylistState.currentGrid = { x = 1, y = 2 }
assertEqual(Choices.here 'place', nil, 'the wilderness')
assertEqual(Choices.here('grid').y, 2, 'its square')

local regions = Choices.list 'Region'
assertEqual(regions[1].label, 'Ashlands', 'choices are in order of name')
assertEqual(regions[1].detail, 'ashlands region', 'with the ID that tells them apart')

-- A global variable is mostly asked to be one number, and can be any range.
says(When.globalVariable { MyMod_Mood = 3 }, 'The global variable mymod_mood is 3')
says(
  isNot(When.globalVariable { a = { min = 2 }, b = { max = 5, min = 3 } }),
  'It is not so that the global variable a is 2 or more or b is 3 to 5'
)
says(When.globalVariable { a = {} }, 'The global variable a is any number')
says(
  When.killCount { mudcrab = { min = 10 }, TotalKills = { min = 50 } },
  'Dead so far: Anyone or anything (50 or more) or Mudcrab (10 or more)'
)
says(isNot(When.killCount { ['caius cosades'] = {} }), 'Not dead so far: Caius Cosades')
says(When.journal { a1_1 = 50 }, 'The quest is under way: Report to Caius (stage 50)')

local moods =
  ConditionTree.fields(When.globalVariable { a = 0, b = { min = 3 }, c = { max = 5, min = 3 } })[1]
---@param row { is: number?, min: number?, max: number? }
---@param is number?
---@param min number?
---@param max number?
---@return nil
local function shows(row, is, min, max)
  assert(row.is == is and row.min == min and row.max == max, 'what the columns of a row show')
end
shows(moods.value[1], 0, nil, nil)
shows(moods.value[2], nil, 3, nil)
shows(moods.value[3], nil, 3, 5)

local typed = PlaylistConditions.rule('globalVariable', {})
local fresh = moods.blank()
fresh.name = 'MyMod_Mood'
moods.store(typed, { fresh, moods.blank(), { max = 5, min = 3, name = 'c' } })
assert(
  PlaylistConditions.equals(PlaylistConditions.validate(typed), {
    kind = 'rule',
    id = 'globalVariable',
    args = { { { max = 1, min = 1, name = 'mymod_mood' }, { max = 5, min = 3, name = 'c' } } },
  }),
  'one number is both ends'
)

-- A new row is filled in with one number, which a range that is typed replaces, and the other way.
fresh.min = 3
moods.store(typed, { fresh })
local entry = typed.args[1][1]
assert(entry.min == 3 and entry.max == nil, 'the start of a range')
fresh.max = 5
moods.store(typed, { fresh })
entry = typed.args[1][1]
assert(entry.min == 3 and entry.max == 5, 'and its end')
fresh.is = 2
moods.store(typed, { fresh })
entry = typed.args[1][1]
assert(entry.min == 2 and entry.max == 2, 'one number again')

assertEqual(#Choices.list 'Actor', 3, 'people, creatures, and all of them')

-- Which variables there are is asked for once, before the list is opened.
local GlobalVariables = require 'scripts.s3.music.globalVariables'
assertEqual(#globalEvents, 1, 'showing the rule asks for the names')
assertEqual(globalEvents[1].data.listNames, true, 'and for nothing else')
assertEqual(#Choices.list 'GlobalVariable', 0, 'not known yet')
GlobalVariables.setNames { 'gamehour', 'mymod_mood' }
assertEqual(Choices.list('GlobalVariable')[2].value, 'mymod_mood', 'known now')
assertEqual(#globalEvents, 1, 'asked once')

print 'S3maphore playlist editor condition tests passed'
