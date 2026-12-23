---@omw-context none

---What a book in a plugin becomes, what it is told when there is a mistake in it, and that a playlist
---written as one reads back the same.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_songbook%.lua$' or '.'
package.path = table.concat({
  StrFormat('%s/content/h3lp_yours3lf/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?/init.lua', root),
  StrFormat('%s/tests/?.lua', root),
  package.path,
}, ';')

---Records by position and by ID, as the engine gives them.
---@param records table[]
---@return table[]
local function store(records)
  for _, record in ipairs(records) do
    records[record.recordId or record.id] = record
  end
  return records
end

local Files = {
  'music/balmora/combat/fight.ogg',
  'music/balmora/one.mp3',
  'music/balmora/two.mp3',
  'music/coast/dawn, and dusk.mp3',
  'music/coast/song #1.mp3',
  'music/coast/waves.ogg',
}

---@type table[]
local Books = {}

package.loaded['openmw.core'] = {
  sendGlobalEvent = function() end,
  contentFiles = { list = { 'Morrowind.esm', 'Tribunal.esm' } },
  dialogue = {
    journal = {
      records = store {
        { id = 'a1_1_findspymaster', questName = 'Report to Caius Cosades' },
        { id = 'a1_2_antabolisinformant', questName = 'Antabolis Informant' },
        { id = 'ms_lookout', questName = 'The Lookout' },
        { id = 'ms_lookout_2', questName = 'The Lookout' },
      },
    },
  },
  factions = {
    records = store {
      { id = 'hlaalu', name = 'Great House Hlaalu' },
      { id = 'mages guild', name = 'Mages Guild' },
    },
  },
  l10n = require('support.l10n').l10n,
  regions = {
    records = store {
      { id = 'ascadian isles region', name = 'Ascadian Isles Region' },
      { id = 'azura\'s coast region', name = 'Azura\'s Coast Region' },
      { id = 'west gash region', name = 'West Gash Region' },
    },
  },
  weather = {
    records = store {
      { name = 'Ashstorm', recordId = 'ashstorm' },
      { name = 'Rain', recordId = 'rain' },
      { name = 'Thunderstorm', recordId = 'thunderstorm' },
    },
  },
}
package.loaded['openmw.self'] = {}
package.loaded['openmw.types'] = {
  Activator = { records = store { { id = 's3m_marker_small_balmora', name = 'Balmora' } } },
  Book = { records = Books },
  Creature = { records = store { { id = 'mudcrab', name = 'Mudcrab' } } },
  NPC = {
    races = { records = store { { id = 'dark elf', name = 'Dark Elf' } } },
    records = store { { id = 'caius cosades', name = 'Caius Cosades' } },
    classes = {
      records = store {
        { id = 'guard', name = 'Guard' },
        { id = 'ordinator', name = 'Ordinator' },
      },
    },
  },
}
package.loaded['openmw.vfs'] = {
  fileExists = function(path)
    for _, file in ipairs(Files) do
      if file == path:lower() then return true end
    end
    return false
  end,
}
package.loaded['scripts.s3.music.playlistState'] = {}
package.loaded['scripts.s3.music.util'] = {
  getTracksFromDirectory = function(prefix)
    local result = {}
    for _, file in ipairs(Files) do
      if file:sub(1, #prefix) == prefix then result[#result + 1] = file end
    end
    return result
  end,
  isTrack = function(path) return path:match '%.%w%w%w%w?$' ~= nil end,
  makeReadOnly = function(value) return value end,
  trackPath = function(path)
    return path:lower():sub(1, 6) == 'music/' and path or StrFormat('music/%s', path)
  end,
}

---@type table<string, true>
local Taken = {}
package.loaded['scripts.s3.music.playlistCatalog'] = {
  ids = function()
    local ids = {}
    for id in next, Taken do
      ids[#ids + 1] = id
    end
    return ids
  end,
  source = function(id) return Taken[id] end,
}
---@type table<string, string>
local Loaded = {}
package.loaded['scripts.s3.music.musicMetadata'] = {
  getDetails = function() return {} end,
  getTrackDisplayName = function() return 'What the player calls it' end,
  loadYamlFile = function(path, text) Loaded[path] = text end,
}

local problems = {}
package.loaded['scripts.s3.music.loadProblems'] = {
  add = function(file, reason, failure)
    problems[#problems + 1] = { failure = failure, file = file, reason = reason }
  end,
}

local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local PlaylistPriority = require 'doc.playlistPriority'
local Registry = require 'scripts.s3.music.playlistConditions.registry'
local Songbook = require 'scripts.s3.music.songbooks'
local Template = require 'scripts.s3.music.songbook.template'
local When = require 'scripts.s3.music.playlistConditions.when'
local write = require 'scripts.s3.music.songbook.writer'

-- Conditions added to the registry need nothing else. The kind of the number is one there is.
for _, spec in ipairs {
  { arguments = { 'nameSet' }, id = 'newIdea' },
  { arguments = { 'objects', 'hour' }, defaults = { hour = 12 }, id = 'nearThings' },
} do
  spec.kind, spec.question = 'rule', 'Modders'
  Registry.rules[spec.id] = spec
  Registry.ordered[#Registry.ordered + 1] = spec
end

---@param text string
---@param id? string
---@return S3maphorePlaylist[]
local function read(text, id)
  for index = #Books, 1, -1 do
    Books[index] = nil
  end
  for index = #problems, 1, -1 do
    problems[index] = nil
  end
  Books[1] = { id = id or 's3m_songbook_test', text = text }
  local result = Songbook.playlists()
  for index = 1, #result do
    assert(result[index].owner == StrFormat('songbook/%s', Books[1].id), result[index].owner)
    result[index] = result[index].playlist
  end
  return result
end

---@return string
local function said()
  local lines = {}
  for index = 1, #problems do
    assert(not problems[index].failure, tostring(problems[index].failure))
    lines[index] = problems[index].reason
  end
  return table.concat(lines, '\n')
end

---@param text string
---@return S3maphorePlaylist
local function readOne(text)
  local result = read(text)
  assert(#problems == 0, said())
  assert(#result == 1, StrFormat('%d playlists', #result))
  return result[1]
end

---@param condition string What is under When, each line indented.
---@return S3maphorePlaylist[]
local function readWhen(condition)
  return read(
    StrFormat('Name: Test\nSongs: balmora\nImportance: Never\nWhen:\n%s', condition),
    's3m_songbook_when'
  )
end

---@param condition string
---@param expected S3maphoreConditionNode
---@return nil
local function plays(condition, expected)
  local result = readWhen(condition)
  assert(#problems == 0, StrFormat('%s\n%s', condition, said()))
  assert(
    PlaylistConditions.equals(result[1].condition, expected),
    StrFormat('%s\nis %s', condition, PlaylistConditions.source(result[1].condition))
  )
end

---@param result S3maphorePlaylist[]
---@param count integer How many playlists there still are.
---@param ... string What has to be said, a part of a problem each.
---@return nil
local function complains(result, count, ...)
  local reasons = said()
  assert(#result == count, StrFormat('%d playlists: %s', #result, reasons))
  assert(#problems == select('#', ...), reasons)
  for index = 1, select('#', ...) do
    local part = select(index, ...)
    assert(problems[index].file:find('s3m_songbook', 1, true), problems[index].file)
    assert(
      problems[index].reason:find(part, 1, true),
      StrFormat('"%s" is not in "%s"', part, problems[index].reason)
    )
  end
end

-- The whole of one.
local balmora = readOne [[
# A note
Name: Balmora Nights
Artist: Somebody
Songs:
  - music/balmora/*
  - coast/waves
    Title: Waves
    Year: 2002
Importance: City
Shuffle: no
Repeat: no
Silence between songs: 10 to 30 seconds
Silence how often: 50%
Fade out: 2
When:
  Region: West Gash Region
  Time: 20 to 6
  In combat: no
  Not:
    Weather: Rain
]]
assert(balmora.id == 'Balmora Nights')
assert(balmora.priority == PlaylistPriority.City)
assert(
  table.concat(balmora.tracks, ' ')
    == 'music/balmora/combat/fight.ogg music/balmora/one.mp3 music/balmora/two.mp3 music/coast/waves.ogg'
)
assert(balmora.randomize == false and balmora.cycleTracks == false and balmora.fadeOut == 2)
local silence = balmora.silenceBetweenTracks
assert(silence.min == 10 and silence.max == 30 and silence.chance == 0.5)
assert(PlaylistConditions.equals(
  balmora.condition,
  When.all {
    When.region { 'west gash region' },
    When.timeOfDay(20, 6),
    When.isInCombat(false),
    When.isNot(When.weatherType { 'rain' }),
  }
))
local details = Loaded['the book s3m_songbook_test']
assert(details:find('artist: "Somebody"', 1, true) and details:find('title: "Waves"', 1, true))
assert(details:find('year: 2002', 1, true), details)

-- The same from the markup a book has, with the line endings of the Construction Set.
local marked = readOne(table.concat({
  '<DIV ALIGN="LEFT"><FONT COLOR="000000" SIZE="3" FACE="Magic Cards">Name: Marked<BR>',
  'Importance: 700<BR>',
  'Songs:<BR>',
  '\tbalmora/one.mp3<BR>',
  '\194\160 - "coast/dawn, and dusk.mp3"<BR>',
  'When:<BR>',
  '\tIn Combat : NO<BR>',
  '\toutdoors: "yes"</FONT></DIV>',
}, '\r\n'))
assert(marked.priority == 700 and marked.randomize == true)
assert(table.concat(marked.tracks, '|') == 'music/balmora/one.mp3|music/coast/dawn, and dusk.mp3')
assert(
  PlaylistConditions.equals(
    marked.condition,
    When.all { When.isInCombat(false), When.cellIsExterior(true) }
  )
)

-- Several playlists, each from its name on.
local several = read [[
Name: One
Songs: balmora/*.ogg
Importance: Battle
When: in combat

Name: Two
Songs: [balmora/one.mp3, coast/waves.ogg]
Importance: Region - 5
When: always
]]
assert(#problems == 0, said())
assert(#several == 2 and several[1].priority == PlaylistPriority.BattleMod)
assert(#several[1].tracks == 1 and #several[2].tracks == 2)
assert(several[2].priority == PlaylistPriority.Region - 5)
assert(PlaylistConditions.equals(several[1].condition, When.isInCombat(true)))
assert(PlaylistConditions.equals(several[2].condition, When.all {}))

-- The template says what a songbook is, and is not one until it is changed.
assert(#read(Template, 's3m_songbook') == 0 and #problems == 0, 'the template is left out')
assert(#read(StrFormat('<DIV>%s</DIV>', Template:gsub('\n', '\r\n')), 's3m_songbook_x') == 0)
assert(#problems == 0, said())
complains(
  read((Template:gsub('My Playlist', 'Mine'))),
  1,
  'There is no song or folder "music/my songs/*"'
)

-- Several songs on one line, though a song can have a comma in its name.
local start = 'Name: A\nImportance: City\nWhen: always\n'
for songs, expected in
  next,
  {
    ['Songs: balmora/one.mp3, coast/*'] = 'balmora/one.mp3 coast/dawn, and dusk.mp3 coast/song #1.mp3 coast/waves.ogg',
    ['Songs: coast/dawn, and dusk.mp3'] = 'coast/dawn, and dusk.mp3',
    ['Songs:\n  - "balmora/one.mp3", coast/waves'] = 'balmora/one.mp3 coast/waves.ogg',
  }
do
  local tracks = table.concat(readOne(StrFormat('%s%s', start, songs)).tracks, ' ')
  assert(tracks:gsub('music/', '') == expected, tracks)
end

-- What it borrows from, however that is written.
Taken = { Explore = true, ['Halls, and more'] = true }
local lent = readOne(
  StrFormat('%sSongs: balmora\nBorrow songs from: explore, Later\nBorrow how often: 25%%', start)
)
assert(table.concat(lent.fallback.playlists, '|') == 'Explore|Later' and not lent.fallback.tracks)
lent = readOne(
  StrFormat(
    '%sSongs: balmora\nBorrow songs from:\n  - halls, and more\n  - coast/*.ogg\n  - balmora/one.mp3',
    start
  )
)
assert(table.concat(lent.fallback.playlists, '|') == 'Halls, and more')
assert(table.concat(lent.fallback.tracks, '|') == 'music/coast/waves.ogg|music/balmora/one.mp3')
Taken = {}
complains(
  read(StrFormat('%sSongs: balmora\nBorrow songs from: gone/*, balmora/one.mp3', start)),
  1,
  'Line 5: There is no song or folder "gone/*"'
)

-- Credits.
readOne(StrFormat('%sSongs:\n  - coast/waves.ogg\n    Artist: Somebody', start))
assert(
  Loaded['the book s3m_songbook_test']:find('title: "waves"', 1, true),
  'not the player\'s name'
)
readOne(StrFormat('%sSongs: balmora\nDescription: One\n  Two: three\n  - four: five\n  six', start))
details = Loaded['the book s3m_songbook_test']
assert(details:find('description: "One Two: three four: five six"', 1, true), details)
complains(
  read(StrFormat('%sSongs:\n  - balmora/*\n    Title: Walls\n    Artist: Somebody', start)),
  1,
  'Line 6: "balmora/*" is more than one song'
)
details = Loaded['the book s3m_songbook_test']
assert(details:find('artist: "Somebody"', 1, true) and not details:find('Walls', 1, true), details)
complains(
  read(StrFormat('%sSongs: balmora\nArtist: Somebody\n  Region: West Gash Region', start)),
  0,
  'Line 6: "Region" cannot be under "Artist"'
)
complains(
  read(StrFormat('%sSongs: balmora\nArtist: Somebody\nArtist: Else', start)),
  0,
  'Line 6: "Artist" is there already, on line 5'
)

-- A dash in front of every key does no harm.
local dashed =
  readOne '- Name: A\n- Importance: City\n- Songs:\n  - balmora\n- When:\n    In combat: no'
assert(#dashed.tracks == 3 and PlaylistConditions.equals(dashed.condition, When.isInCombat(false)))
complains(read '- Name: A\n- hello', 0, 'Line 2: "hello"', 'Songs', 'Importance', 'When')

-- What is under When.
local Night = When.playlistTimeOfDay 'night'
plays(
  '  regions: ascadian isles region, West Gash Region',
  When.region {
    'ascadian isles region',
    'west gash region',
  }
)
plays('  Region: ["Azura\'s Coast Region"]', When.region { 'azura\'s coast region' })
plays(
  '  Region:\n    - West Gash Region\n    - Ascadian Isles Region',
  When.region {
    'west gash region',
    'ascadian isles region',
  }
)
plays('  Weather: rain or thunderstorm', When.weatherType { 'rain', 'thunderstorm' })
plays('  Weather: not rain', When.isNot(When.weatherType { 'rain' }))
plays('  Place: Balmora, Guild of Mages', When.cellNameExact { 'balmora, guild of mages' })
plays(
  '  Place contains:\n    - Vivec\n    But not: Sewers',
  When.cellNameMatch {
    allowed = { 'vivec' },
    disallowed = { 'sewers' },
  }
)
plays('  Place: Balmora or Caldera', When.cellNameExact { 'balmora', 'caldera' })
plays('  Place: "This or That"', When.cellNameExact { 'this or that' })
plays('  Indoors: yes', When.cellIsExterior(false))
plays(
  '  - indoors\n  - not in combat',
  When.all {
    When.cellIsExterior(false),
    When.isInCombat(false),
  }
)
plays('  Time: 8pm to 6 am', When.timeOfDay(20, 6))
plays('  Time: between 20:00 and 6:00', When.timeOfDay(20, 6))
plays('  Time: 20–6', When.timeOfDay(20, 6))
plays('  Time: night', Night)
plays(
  '  Part of the day: [night, evening]',
  When.any {
    Night,
    When.playlistTimeOfDay 'evening',
  }
)
plays(
  '  Quest: a1_1_findspymaster from 1 to 14',
  When.journal {
    a1_1_findspymaster = { max = 14, min = 1 },
  }
)
plays(
  '  Quest: The Lookout 10 or more',
  When.journal {
    ms_lookout = { min = 10 },
    ms_lookout_2 = { min = 10 },
  }
)
plays(
  '  Quest:\n    A1_1_FindSpymaster: up to 5\n    - ms_lookout',
  When.any({
    PlaylistConditions.rule('journal', {
      { name = 'ms_lookout', min = 1 },
      { name = 'a1_1_findspymaster', max = 5 },
    }),
  }).children[1]
)
plays(
  '  Enemy faction: Mages Guild more than 3',
  When.combatTargetFaction {
    ['mages guild'] = { min = 4 },
  }
)
plays('  Enemy faction: hlaalu', When.combatTargetFaction { hlaalu = {} })
plays('  Enemy type: Undead', When.combatTargetType { 'undead' })
plays(
  '  Enemy level: 0 to 5 levels',
  When.combatTargetLevelDifference {
    absolute = { max = 5, min = 0 },
  }
)
plays(
  '  Enemy level: 0.5 to 2 times mine',
  When.combatTargetLevelDifference {
    relative = { max = 2, min = 0.5 },
  }
)
plays('  Enemy stats: health below 50%', When.dynamicStatThreshold { health = { max = 0.5 } })
plays('  Fighting vampires: no', When.isNot(When.fightingVampires()))
plays('  Health: below 35%', When.normalizedHealth('<', 0.35))
plays(
  '  Health: 20% to 50%',
  When.all {
    When.normalizedHealth('>=', 0.2),
    When.normalizedHealth('<=', 0.5),
  }
)
plays('  Object count: not 5', When.objectCount('~=', 5))
plays('  Object type: creature 3 or more', When.typeCount { min = 3, type = 'Creature' })
plays(
  '  Map square:\n    - -3, -2\n    - (4, 5)',
  When.exteriorGrid {
    { x = -3, y = -2 },
    { x = 4, y = 5 },
  }
)
plays('  Merchant: magic items', When.localMerchantType { 'MagicItems' })
plays('  Mod: tribunal.esm', When.staticContentFile { 'tribunal.esm' })
plays(
  '  Object: ex_hlaalu_b_01, ex_hlaalu_b_02',
  When.objectExact {
    'ex_hlaalu_b_01',
    'ex_hlaalu_b_02',
  }
)
plays('  Tileset: dwemer', When.objectExact(require('doc.tilesets').Dwemer))
plays('  Object:\n    Tileset: Dwemer', When.objectExact(require('doc.tilesets').Dwemer))
plays('  Spell school: destruction', When.selectedSpellSchool 'destruction')
plays(
  [[
  Any of:
    - Region: West Gash Region
      Time: night
    - Not:
        In combat: yes
        Weather: rain
    Mod tag: caves]],
  When.any {
    When.all { When.region { 'west gash region' }, Night },
    When.isNot(When.any { When.isInCombat(true), When.weatherType { 'rain' } }),
    When.contentTag { 'caves' },
  }
)

-- Every condition can be written as its ID.
local Names = require 'scripts.s3.music.songbook.names'
for _, spec in ipairs(Registry.ordered) do
  assert(Names.findCondition(spec.id) == spec, spec.id)
  assert(Names.findCondition(Names.condition(spec)) == spec, Names.condition(spec))
end
assert(Names.findCondition 'New ideas' == Registry.rules.newIdea)
assert(Names.condition(Registry.rules.newIdea) == 'New idea')
plays('  New idea: one, two', PlaylistConditions.rule('newIdea', { 'one', 'two' }))
plays('  Near things: a', PlaylistConditions.rule('nearThings', { 'a' }, 12))
plays(
  '  Near things:\n    - a\n    - b\n    Hour: 3',
  PlaylistConditions.rule('nearThings', { 'a', 'b' }, 3)
)
plays('  Near things: Dwemer', PlaylistConditions.rule('nearThings', { tileset = 'Dwemer' }, 12))
complains(readWhen '  Near things:\n    - a\n    Hour: far', 0, 'Line 7: "Hour" cannot be "far"')
complains(readWhen '  Near things: a\n    Distance: 3', 0, 'Line 6: "Distance" cannot be under')

-- Every importance has a name that reads back.
for name, value in next, PlaylistPriority do
  assert(Names.findPriority(name) == value, name)
  assert(Names.findPriority(Names.priority(value)) == value, name)
end

-- Mistakes. Each says the line and what would do.
complains(
  readWhen '  Regoin: West Gash Region',
  0,
  'Line 5: There is no condition "Regoin". Did you mean Region'
)
complains(readWhen '  Zzz: 1', 0, 'It can be one of these: ')
complains(readWhen '  Region: West Gahs Region', 1, 'West Gash Region')
complains(readWhen '  Weather: Rainy', 0, 'Ashstorm, Rain, Thunderstorm')
complains(readWhen '  Time: 20:30 to 6', 0, 'two whole hours')
complains(readWhen '  Time: 20 to 25', 0, 'two whole hours')
complains(readWhen '  Time:', 0, '"Time" has nothing after it')
complains(readWhen '  In combat: maybe', 0, '"In combat" cannot be "maybe". It takes yes or no')
complains(readWhen '  Health: low', 0, 'below 50%')
complains(readWhen '  Quest:\n    ms_lookout: soon', 0, 'Line 6: "ms_lookout" cannot be "soon"')
complains(readWhen '  Quest: ms_lokout', 1, 'ms_lookout')
complains(readWhen '  Map square: here', 0, 'two whole numbers')
complains(readWhen '  Object type: creatur 3', 0, 'creature')
complains(readWhen '  Tileset: Dwarven', 0, 'Dwarven')
complains(
  readWhen '  Region: West Gash Region\n    Weather: Rain',
  0,
  'Line 6: "Weather" cannot be under "Region"'
)
complains(
  readWhen '  Region:\n    - West Gash Region\n      Weather: Rain',
  0,
  'Line 7: "Weather" cannot be under "Region"'
)
complains(readWhen '  In combat: no\n    - what', 0, '"what" cannot be under "In combat"')
complains(
  readWhen '  Region: West Gash Region\n  Region: Ascadian Isles Region',
  1,
  'Line 4: "Region" is there more than once'
)
plays(
  '  Not:\n    Region: West Gash Region\n    Region: Ascadian Isles Region',
  When.isNot(When.any {
    When.region { 'west gash region' },
    When.region { 'ascadian isles region' },
  })
)
plays('  Near object: ex_dae_azura\n    Distance: 1500', When.nearObject({ 'ex_dae_azura' }, 1500))
plays(
  '  Tileset share: Dwemer\n    Share: 30%',
  When.tilesetShare(require('doc.tilesets').Dwemer, 0.3)
)
complains(readWhen '  Map square: [-3, -2]', 0, '"Map square" cannot be "[-3, -2]"')
complains(readWhen '  Time: 8 to 8', 0, 'Line 5: "Time" cannot be "8 to 8"')
complains(readWhen '  Time: midnight to midnight', 0, 'no time at all')
complains(
  readWhen '  Time: 20 to 23\n  Time: 5 to 8',
  1,
  'Line 4: "Time" is there more than once, and all'
)
plays('  Time: 20 to 6\n  Time: 5 to 8', When.all { When.timeOfDay(20, 6), When.timeOfDay(5, 8) })
complains(readWhen '  Health: 50%', 1, 'Write "below 50%" or "above 50%"')
complains(readWhen '  Enemy stats: magicka exactly 0.5', 1, '"magicka" is hardly ever exactly 50%')
plays('  Health: 100%', When.normalizedHealth(1))
complains(readWhen '  Any of:', 0, '"Any of" has nothing after it')
complains(readWhen '  Regionn: a\n  Wether: b', 0, 'Line 5', 'Line 6')
complains(
  read 'Name: A\nSongs: balmora\nImportance: City\nWhen:\nRegion: West Gash Region',
  0,
  'Line 4: "When" has nothing after it',
  'Line 5: "Region" belongs under "When"'
)
complains(
  read 'Name: A\nSongs: balmora',
  0,
  'needs a line for "Importance"',
  'needs a line for "When"'
)
complains(
  read 'Name: A\nSongs:\n  - balmora\n  - nowhere/*\n  - gone.mp3\nImportance: City\nWhen: always',
  1,
  'Line 4: There is no song or folder "nowhere/*"',
  'Line 5: There is no song or folder "gone.mp3"'
)
complains(
  read 'Name: A\nSongs: balmora\nImportance: Town\nWhen: always',
  0,
  'Line 3: "Town" is not an importance. It can be a number up to 1000, or one of these: Special'
)
complains(read 'Name: A\nSongs: balmora\nImportance: 2000\nWhen: always', 0, 'up to 1000')
complains(
  read 'Name: A\nSongs: balmora\nImportance: City\nWhen:\n  In combat: yes\n  Weather: rain',
  1,
  'Line 3: It plays only while fighting'
)
complains(
  read 'Name: A\nSongs: balmora\nImportance: Battle\nWhen: not in combat',
  1,
  'Line 3: It plays only while not fighting'
)
for condition, expected in
  next,
  {
    ['Exploring: yes'] = 'not fighting',
    ['Not: in combat'] = 'not fighting',
    ['Not:\n    In combat: yes\n    Weather: rain'] = 'not fighting',
    ['Any of:\n    In combat: no\n    Exploring: yes'] = 'not fighting',
    ['Any of:\n    In combat: no\n    Weather: rain'] = false,
    ['Not: fighting vampires'] = false,
    ['Not:\n    All of:\n      In combat: yes\n      Weather: rain'] = false,
  }
do
  local result =
    read(StrFormat('Name: A\nSongs: balmora\nImportance: Battle\nWhen:\n  %s', condition))
  if expected then
    complains(result, 1, expected)
  else
    complains(result, 1)
  end
end
complains(
  read 'Name: A\nSongs: balmora\nImportance: City\nWhen:\n  Not: exploring',
  1,
  'Line 3: It plays only while fighting'
)
complains(
  read 'Name: A\nSongs: balmora\nImportance: City\nSufle: yes\nShuffle: 3\nShuffle: no\nWhen: always',
  0,
  'Line 4: There is no "Sufle". Did you mean one of these: Shuffle',
  'Line 5: "Shuffle" cannot be "3"',
  'Line 6: "Shuffle" is there already, on line 5'
)
complains(
  read 'Name: A\nhello there\nSongs: balmora\nImportance: City\nWhen: always',
  0,
  'Line 2: "hello there" is not understood'
)
complains(read 'Name: Special\nSongs: balmora\nImportance: City\nWhen: always', 0, 'reserved')
complains(read '<DIV></DIV>\r\n', 0, 'nothing in it')
complains(read('Name: x', 'my_s3m_songbook'), 0, 'starts with s3m_songbook')
Taken.Explore = true
complains(
  read 'Name: Explore\nSongs: balmora\nImportance: City\nWhen: always',
  0,
  'Another playlist is called "Explore"'
)
assert(#read('nonsense', 'bk_songbook_of_dagoth') == 0 and #problems == 0, 'another mod\'s book')

---Write a playlist as a songbook, and read that.
---@param playlist S3maphorePlaylist
---@param given? S3maphoreDetails
---@param songs? table<string, S3maphoreDetails>
---@return S3maphorePlaylist
---@return string text
local function roundTrip(playlist, given, songs)
  local properties = {}
  for _, key in ipairs(require('scripts.s3.music.playlistReconciler').properties) do
    properties[key] = playlist[key]
  end
  local text = write(playlist.id, {
    condition = PlaylistConditions.serialize(playlist.condition),
    kind = 'user',
    properties = properties,
  }, nil, given or {}, songs or {})
  assert(not text:find '#', 'a text field takes # for the start of a color')
  local result = read(text)
  for index = 1, #problems do
    -- What the test's small world does not have.
    local reason = problems[index].reason
    assert(
      reason:find('There is no song', 1, true) or reason:find('Nothing in this game', 1, true),
      StrFormat('%s\n%s', reason, text)
    )
  end
  assert(#result == 1, text)
  return result[1], text
end

---@param playlist S3maphorePlaylist
---@return nil
local function readsBack(playlist)
  local copy, text = roundTrip(playlist)
  assert(copy.id == playlist.id, text)
  assert(copy.priority == playlist.priority, text)
  assert(copy.randomize == (playlist.randomize == true), text)
  assert(PlaylistConditions.equals(copy.condition, playlist.condition), text)
  for _, key in ipairs { 'fadeOut', 'fallback', 'interruptMode', 'silenceBetweenTracks', 'tracks' } do
    assert(PlaylistConditions.equals(copy[key], playlist[key]), StrFormat('%s\n%s', key, text))
  end
  for _, key in ipairs { 'active', 'cycleTracks' } do
    assert((copy[key] == false) == (playlist[key] == false), text)
  end
  assert((copy.playOneTrack == true) == (playlist.playOneTrack == true), text)
end

readsBack {
  active = false,
  condition = When.all { When.any {}, When.all {}, When.isNot(When.any { When.isInCombat() }) },
  cycleTracks = false,
  fadeOut = 0.5,
  fallback = {
    playlistChance = 0.33,
    playlists = { 'ms/region/odd: "name"' },
    tracks = { 'music/coast/waves.ogg' },
  },
  id = 'not, a "simple" name: at all',
  interruptMode = 3,
  playOneTrack = true,
  priority = 333.5,
  silenceBetweenTracks = { chance = 0.07, max = 12, min = 3 },
  tracks = {
    'music/coast/song #1.mp3',
    'music/coast/a & b &num; "c" <br>.mp3',
    'music/coast/dawn, and dusk.mp3',
    'music/[odd]: x.mp3',
  },
}

for _, condition in ipairs {
  When.all { When.isInCombat() },
  When.any { When.isInCombat('~=', true), When.isNot(When.isNot(When.isInCombat())) },
  When.cellNameMatch { allowed = {}, disallowed = { 'a', 'b' } },
  When.cellNameMatch { allowed = { 'one' }, disallowed = { 'a, b' } },
  When.cellNameExact { 'not here', 'this or that', ' spaced ', '[x]', 'x: y', '"', 'æøå' },
  When.region {},
  When.region { 'nowhere, or elsewhere' },
  When.journal {
    a = {},
    b = { max = 3 },
    ['c d: 5 or more'] = { min = 5 },
    d = { max = 2, min = 2 },
  },
  When.combatTargetFaction { hlaalu = {}, ['mages guild'] = { max = 9, min = 1 } },
  When.combatTargetLevelDifference { absolute = { min = -3 } },
  When.combatTargetLevelDifference { relative = { max = 1.25, min = 0.75 } },
  When.dynamicStatThreshold { fatigue = { min = 0.1 }, health = { max = 0.07, min = 0.01 } },
  When.dynamicStatThreshold {},
  When.exteriorGrid { { x = -3, y = 4 }, { x = 0, y = -12 } },
  When.exteriorGrid {},
  When.localMerchantType { 'MagicItems', 'Misc' },
  When.typeCount { max = 7, type = 'Miscellaneous' },
  When.typeCount { type = 'NPC' },
  When.objectExact(require('doc.tilesets').Dwemer),
  When.objectExact { 'a_1', 'b' },
  When.fightingVampires(),
  When.playlistTimeOfDay('~=', 'night'),
  When.timeOfDay(0, 24),
  When.normalizedHealth('<', 0.07),
  When.normalizedHealth('>=', 0.29),
  When.normalizedMagicka('~=', 1),
  When.objectCount('>', 1000),
  When.cellWaterLevel('<=', -1.5),
  PlaylistConditions.rule('nearThings', { 'a' }, 12),
  PlaylistConditions.rule('nearThings', { 'a', 'b' }, 10),
  PlaylistConditions.rule('nearThings', { tileset = 'Dwemer' }, 10),
} do
  readsBack {
    condition = condition,
    id = 'one',
    priority = PlaylistPriority.Never,
    interruptMode = 2,
    tracks = { 'music/balmora/one.mp3' },
  }
end

roundTrip({
  condition = When.all {},
  id = 'credits',
  priority = 500,
  tracks = { 'music/coast/song #1.mp3' },
}, { artist = 'A: B', description = 'Two\nlines', title = 'Shown' }, {
  ['music/coast/song #1.mp3'] = { title = 'Song #1', year = 1999 },
})
local yaml = Loaded['the book s3m_songbook_test']
assert(yaml:find('title: "Shown"', 1, true) and yaml:find('artist: "A: B"', 1, true), yaml)
assert(yaml:find('title: "Song \\x231"', 1, true) and yaml:find('year: 1999', 1, true), yaml)

for _, id in ipairs { 'nearThings', 'newIdea' } do
  table.remove(Registry.ordered)
  Registry.rules[id] = nil
end

-- A property there is no key for is not left out without a word.
local Reconciler = require 'scripts.s3.music.playlistReconciler'
local validateEntry = Reconciler.validateEntry
Reconciler.validateEntry = function() end
Reconciler.properties[#Reconciler.properties + 1] = 'unheard'
local isWritten, refusal = pcall(write, 'odd', {
  condition = PlaylistConditions.serialize(When.all {}),
  kind = 'user',
  properties = { priority = 500, tracks = {}, unheard = 'of' },
}, nil, {}, {})
assert(not isWritten and refusal:find('A songbook cannot say "unheard"', 1, true), refusal)
Reconciler.validateEntry = validateEntry
table.remove(Reconciler.properties)

-- Every shipped playlist. Luau has no files to read, and they are the same on both runtimes.
local count = 0
if io then
  local environment = setmetatable({
    INTERRUPT = { Me = 0, Never = 2, Other = 1, Override = 3 },
    PlaylistPriority = PlaylistPriority,
    Tilesets = require 'doc.tilesets',
    When = When,
  }, { __index = _G })
  local listing =
    assert(io.popen(StrFormat('ls \'%s/content/s3maphore\'/*/[Pp]laylists/*.lua', root), 'r'))
  for path in listing:lines() do
    local handle = assert(io.open(path, 'r'))
    local code = handle:read '*a'
    handle:close()
    for _, playlist in ipairs(setfenv(assert(loadstring(code, path)), environment)()) do
      playlist.tracks = playlist.tracks or { 'music/balmora/one.mp3' }
      for _, tracks in ipairs { playlist.tracks, playlist.fallback and playlist.fallback.tracks } do
        for index, track in ipairs(tracks) do
          tracks[index] = track:lower():sub(1, 6) == 'music/' and track
            or StrFormat('music/%s', track)
        end
      end
      -- Its default is not written.
      if playlist.interruptMode == 0 and playlist.priority ~= PlaylistPriority.Never then
        playlist.interruptMode = nil
      end
      Taken = {}
      readsBack(playlist)
      count = count + 1
    end
  end
  listing:close()
  assert(count > 100, 'no shipped playlists were found')

  -- The guide names every condition, and its example works.
  local handle =
    assert(io.open(StrFormat('%s/content/s3maphore/docs/getting-started/songbooks.md', root), 'r'))
  local guide = handle:read '*a'
  handle:close()
  for _, spec in ipairs(Registry.ordered) do
    local row = StrFormat('\n| `%s` | `%s` |', Names.condition(spec), spec.id)
    assert(guide:find(row, 1, true), StrFormat('the guide has no row that starts with %s', row))
    local examples = guide:match(StrFormat('%s ([^|]+) |', row:gsub('%p', '%%%0')))
    for example in examples:gmatch '`([^`]+)`' do
      local result = readWhen(StrFormat('  %s: %s', Names.condition(spec), example))
      assert(#result == 1, StrFormat('%s: %s\n%s', spec.id, example, said()))
    end
  end
  for name, value in next, PlaylistPriority do
    local row = StrFormat('\n| `%s` |', Names.priority(value))
    assert(guide:find(row, 1, true), StrFormat('the guide has no row for %s', name))
  end
  local examples = 0
  for block in guide:gmatch '```text\n(.-)```' do
    if block:find('Name:', 1, true) then
      local result = read(block)
      assert(#result > 0, StrFormat('%s\n%s', said(), block))
      examples = examples + 1
    end
  end
  assert(examples > 0, 'the guide has an example')
end

-- With the rest of S3maphore: it is loaded after the playlist files, it plays, and a problem is told.
local Core = require 'support.s3maphoreCore'

---@param text string
---@return table game
local function bootWith(text)
  local game = Core.boot {
    prepare = function(modules)
      modules['openmw.types'].Book.records = { { id = 's3m_songbook_boot', text = text } }
    end,
    playlists = {
      ['playlists/file.lua'] = [=[return { {
        condition = When.all {},
        id = 'File',
        priority = PlaylistPriority.Explore,
        tracks = { 'music/file.mp3' },
      } }]=],
    },
    plays = true,
  }
  game.start()
  return game
end

local game = bootWith 'Name: Book\nImportance: City\nSongs: book.mp3\nWhen: always'
assert(game.logged '2 playlists loaded' == 1, 'the file and the book')
assert(game.music.track == 'music/book.mp3', tostring(game.music.track))
assert(#game.messages == 0, game.messages[1])

game = bootWith 'Name: File\nImportance: City\nSongs: book.mp3\nWhen: always'
assert(game.music.track == 'music/file.mp3', 'the name of a file\'s playlist is taken')
assert(game.logged 'Another playlist is called "File" already' == 1)
assert(#game.messages == 1 and game.messages[1]:find('the book s3m_songbook_boot', 1, true))

print(StrFormat('S3maphore songbook tests passed: %d shipped playlists', count))
