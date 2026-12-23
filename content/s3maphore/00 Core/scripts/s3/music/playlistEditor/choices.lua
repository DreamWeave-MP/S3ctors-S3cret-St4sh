---@module 'doc.s3maphoreTypes'
---@omw-context player

---What there is to pick from for a condition, by what the game and its mods have, and what each is
---called. Also where the player is, for a condition that is about here.

local core = require 'openmw.core'
local types = require 'openmw.types'

local GlobalVariables = require 'scripts.s3.music.globalVariables'
local MusicMarkers = require 'scripts.s3.music.musicMarkers'
local MusicSpots = require 'scripts.s3.music.musicSpots'
local ObjectRecords = require 'scripts.s3.music.nearby.records'
local PlaylistState = require 'scripts.s3.music.playlistState'
local Text = require 'scripts.s3.music.text'
local Tilesets = require 'doc.tilesets'

local Next, Pairs, StrFormat, StrLower, TableSort, ToString =
  next, pairs, string.format, string.lower, table.sort, tostring

-- Fixed lists, each named in the l10n file under the kind and the value.
local Fixed = {
  EnemyType = { 'npc', 'creatures', 'daedra', 'humanoid', 'undead' },
  ObjectType = {
    'Activator',
    'Apparatus',
    'Armor',
    'Book',
    'Clothing',
    'Container',
    'Creature',
    'Door',
    'Ingredient',
    'Light',
    'Lockpick',
    'Miscellaneous',
    'NPC',
    'Potion',
    'Probe',
    'Repair',
    'Static',
    'Weapon',
  },
  Service = {
    'Apparatus',
    'Armor',
    'Barter',
    'Books',
    'Clothing',
    'Enchanting',
    'Ingredients',
    'Lights',
    'MagicItems',
    'Misc',
    'Picks',
    'Potions',
    'Probes',
    'Repair',
    'RepairItem',
    'Spellmaking',
    'Spells',
    'Training',
    'Travel',
    'Weapon',
  },
}

local Named = {
  DayPeriod = true,
  EnemyType = true,
  Movement = true,
  ObjectType = true,
  Service = true,
  SpellSchool = true,
}

---@type any[]?
local actors

---Everything that can die, in one list, and all of it together.
---@return any
local function actorRecords()
  if actors then return actors end

  local everyone = { id = 'totalkills', name = Text 'AnyActor' }
  actors = { everyone, totalkills = everyone }
  local stores = { types.NPC.records, types.Creature.records }
  for storeIndex = 1, #stores do
    local store = stores[storeIndex]
    for index = 1, #store do
      local record = store[index]
      actors[#actors + 1], actors[record.id] = record, record
    end
  end
  return actors
end

---@type table<string, fun(): any>
local Records = {
  Actor = actorRecords,
  Class = function() return types.NPC.classes.records end,
  Faction = function() return core.factions.records end,
  MusicMarker = function() return MusicMarkers.all().places end,
  Person = function() return types.NPC.records end,
  Quest = function() return core.dialogue.journal.records end,
  Race = function() return types.NPC.races.records end,
  Region = function() return core.regions.records end,
  Weather = function() return core.weather.records end,
}

---@type table<string, S3maphoreChoice[]>
local lists = {}

---@param left S3maphoreChoice
---@param right S3maphoreChoice
---@return boolean
local function byLabel(left, right)
  local leftKey, rightKey = StrLower(left.label), StrLower(right.label)
  if leftKey == rightKey then return left.value < right.value end
  return leftKey < rightKey
end

---Everything around the player that stays where it is, by its ID.
---@return S3maphoreChoice[]
local function objectsAround()
  local result = {}
  for recordId in Pairs(PlaylistState.objectsByRecord) do
    if ObjectRecords.isFixture(recordId) then
      result[#result + 1] =
        { detail = ObjectRecords.nameOf(recordId), label = recordId, value = recordId }
    end
  end
  TableSort(result, byLabel)
  return result
end

local Choices = {}

---Ask for what is not known at once, such as when a field that is filled in with it is shown.
---@param kind? string
---@return nil
function Choices.prepare(kind)
  if kind == 'GlobalVariable' then GlobalVariables.names() end
end

---What to call a value of a kind. One nothing is known about is called what it is.
---@param kind? string
---@param value string
---@return string
function Choices.name(kind, value)
  if not kind then return value end
  if Named[kind] then return Text(StrFormat('%s_%s', kind, value)) end

  local read = Records[kind]
  local record = read and read()[value] --[[@as any]]
  -- Some of those one can talk to are creatures, a few gods among them.
  if not record and kind == 'Person' then record = types.Creature.records[value] end
  if not record and kind == 'MusicMarker' then record = MusicSpots.get(value) end
  if not record then return value end
  local name = kind == 'Quest' and record.questName or record.name
  return name and name ~= '' and name or value
end

---Everything of a kind, by name.
---@param kind string
---@return S3maphoreChoice[]
function Choices.list(kind)
  if kind == 'NearbyObject' then return objectsAround() end

  local result = lists[kind]
  if result then return result end

  result = {}
  local fixed, read = Fixed[kind], Records[kind]
  if fixed then
    for index = 1, #fixed do
      result[index] = { label = Choices.name(kind, fixed[index]), value = fixed[index] }
    end
  elseif kind == 'ContentFile' then
    for index = 1, #core.contentFiles.list do
      local file = StrLower(core.contentFiles.list[index])
      result[index] = { label = file, value = file }
    end
  elseif kind == 'GlobalVariable' then
    local names = GlobalVariables.names()
    if not names then return result end
    for index = 1, #names do
      result[index] = { label = names[index], value = names[index] }
    end
  elseif kind == 'Tileset' then
    for name in Next, Tilesets do
      result[#result + 1] = { label = name, value = name }
    end
  elseif read then
    ---@param records any
    ---@return nil
    local function add(records)
      for index = 1, #records do
        local record = records[index] --[[@as any]]
        local id = StrLower(kind == 'Weather' and record.recordId or record.id)
        local name = Choices.name(kind, id)
        -- Quests share names, and most of what mods add to a kind has only an ID.
        result[#result + 1] = { detail = name ~= id and id or nil, label = name, value = id }
      end
    end

    add(read())
    if kind == 'Person' then add(types.Creature.records) end
    if kind == 'MusicMarker' then
      local places = MusicMarkers.all().places
      MusicSpots.each(function(spot)
        if not places[spot.id] then
          local detail = spot.name ~= spot.id and spot.id or nil
          result[#result + 1] = { detail = detail, label = spot.name, value = spot.id }
        end
      end)
    end
  end

  TableSort(result, byLabel)
  -- The player can make another spot at any time.
  if kind ~= 'MusicMarker' then lists[kind] = result end
  return result
end

---Where the player is: a name to add to a condition, or a map square. Nil when there is none.
---@param what 'place'|'region'|'weather'|'grid'|'marker'|'object'
---@return string|S3maphoreCellGrid|nil
function Choices.here(what)
  if what == 'object' then return require 'scripts.s3.music.nearby.lookedAt'() end

  if what == 'grid' then
    local grid = PlaylistState.currentGrid
    return grid and { x = grid.x, y = grid.y } or nil
  end

  ---@type string?
  local value = PlaylistState.cellName
  -- The wilderness has no name of its own, only a map square.
  if PlaylistState.currentGrid and value == StrLower(PlaylistState.cellId or '') then
    value = nil
  end
  if what == 'region' then
    value = PlaylistState.nearestRegion
  elseif what == 'weather' then
    value = PlaylistState.weather
  elseif what == 'marker' then
    value = PlaylistState.musicPlace
  end
  if value == nil or value == '' then return end
  return ToString(value)
end

return Choices
