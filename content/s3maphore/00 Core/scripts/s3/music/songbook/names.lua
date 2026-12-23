---@module 'doc.s3maphoreTypes'
---@omw-context player

---What a songbook calls things. Every condition of the registry goes by its ID and by the names
---here; one without a name here is still written as its ID, or as the words in it.

local Choices = require 'scripts.s3.music.playlistEditor.choices'
local PlaylistPriority = require 'doc.playlistPriority'
local Registry = require 'scripts.s3.music.playlistConditions.registry'
local Text = require 'scripts.s3.music.text'

local MathAbs, MathMax, MathMin, Next, PCall, StrByte, StrFind, StrFormat, StrGsub, StrLower, StrSub, StrUpper, TableConcat, TableSort =
  math.abs,
  math.max,
  math.min,
  next,
  pcall,
  string.byte,
  string.find,
  string.format,
  string.gsub,
  string.lower,
  string.sub,
  string.upper,
  table.concat,
  table.sort

local LongestList, MostGuesses = 25, 3

---@type table<string, string[]> The first is what an exported playlist says.
local ConditionNames = {
  areaHasHostileActors = { 'Enemies nearby' },
  cellContainsTagged = { 'Object tag' },
  cellHasHostileActors = { 'Enemies here' },
  cellHasTag = { 'Place tag', 'Cell tag' },
  cellHasWater = { 'Water', 'Has water' },
  cellIsExterior = { 'Outdoors', 'Outside', 'Exterior' },
  cellIsWilderness = { 'Wilderness', 'In the wilderness' },
  cellNameExact = { 'Place', 'Cell', 'Place name', 'Cell name', 'Location' },
  cellNameMatch = { 'Place contains', 'Place name contains', 'Cell contains', 'Cell name contains' },
  cellWaterLevel = { 'Water level' },
  combatTargetClass = { 'Enemy class' },
  combatTargetExact = { 'Enemy', 'Enemy name' },
  combatTargetFaction = { 'Enemy faction' },
  combatTargetLevelDifference = { 'Enemy level' },
  combatTargetMatch = { 'Enemy contains', 'Enemy name contains' },
  combatTargetTagged = { 'Enemy tag' },
  combatTargetType = { 'Enemy type', 'Kind of enemy' },
  contentTag = { 'Mod tag' },
  dynamicStatThreshold = { 'Enemy stats' },
  exteriorGrid = { 'Map square', 'Grid' },
  fightingVampires = { 'Fighting vampires', 'Vampires' },
  isExploring = { 'Exploring' },
  isInCombat = { 'In combat', 'Combat', 'Fighting' },
  journal = { 'Quest', 'Journal' },
  localMerchantType = { 'Merchant', 'Service', 'Shop' },
  movementMode = { 'Movement', 'Moving' },
  normalizedFatigue = { 'Fatigue', 'My fatigue', 'Your fatigue' },
  normalizedHealth = { 'Health', 'My health', 'Your health' },
  normalizedMagicka = { 'Magicka', 'My magicka', 'Your magicka' },
  objectCount = { 'Object count', 'Number of objects' },
  objectExact = { 'Object' },
  playlistTimeOfDay = { 'Part of the day' },
  region = { 'Region' },
  selectedSpellSchool = { 'Spell school', 'Spell' },
  staticContentFile = { 'Mod', 'Content file', 'Plugin' },
  timeOfDay = { 'Time', 'Time of day', 'Hour' },
  typeCount = { 'Object type' },
  weatherType = { 'Weather' },
}

---Names that say the opposite of a condition.
local Opposites = { cellIsExterior = { 'Indoors', 'Inside', 'Interior' } }

---@type table<string, string[]>
local PriorityNames = {
  BattleMarker = { 'Battle marker' },
  BattleMod = { 'Battle', 'Combat' },
  BattleVanilla = { 'Battle in the game' },
  CellExact = { 'Place', 'Cell', 'One place' },
  CellMatch = { 'Place name' },
  Explore = { 'Anywhere', 'Explore', 'Exploration' },
  MerchantType = { 'Merchant', 'Shop' },
  TimeOfDay = { 'Time of day', 'Time' },
  Tileset = { 'Tileset', 'Building', 'Cave' },
}

---Kinds that list what is around the player, which is not all there is.
local HereOnly = { NearbyObject = true }

local SongbookNames = {}

---A name without what people write differently: case, spaces, punctuation and a plural.
---@param name string
---@return string
local function keyOf(name)
  local key = StrGsub(StrLower(name), '[%s%p]', '')
  return #key > 3 and StrGsub(StrGsub(key, 'ies$', 'y'), 's$', '') or key
end

SongbookNames.key = keyOf

---The words in an ID such as globalVariable.
---@param id string
---@return string
local function wordsOf(id)
  local words = StrLower((StrGsub(id, '(%l)(%u)', '%1 %2')))
  return StrFormat('%s%s', StrUpper(StrSub(words, 1, 1)), StrSub(words, 2))
end

SongbookNames.words = wordsOf

---How many letters have to change to make one name of another.
---@param left string
---@param right string
---@return integer
local function distance(left, right)
  local previous = {}
  for column = 0, #right do
    previous[column] = column
  end
  for row = 1, #left do
    local current = { [0] = row }
    for column = 1, #right do
      local same = StrByte(left, row) == StrByte(right, column)
      current[column] = MathMin(
        previous[column] + 1,
        current[column - 1] + 1,
        previous[column - 1] + (same and 0 or 1)
      )
    end
    previous = current
  end
  return previous[#right]
end

---@param names string[]
---@return string
local function listed(names) return TableConcat(names, ', ') end

SongbookNames.listed = listed

---The names that look like one that was written.
---@param text string
---@param names string[]
---@return string?
local function guess(text, names)
  local wanted, near = keyOf(text), {}
  for index = 1, #names do
    local name = keyOf(names[index])
    local away
    if
      #wanted > 2 and StrFind(name, wanted, 1, true)
      or #name > 2 and StrFind(wanted, name, 1, true)
    then
      away = MathAbs(#name - #wanted) / 100
    elseif MathAbs(#name - #wanted) <= 3 then
      away = distance(wanted, name)
      if away > (#wanted < 4 and 1 or MathMax(2, #wanted / 3)) then away = nil end
    end
    if away then near[#near + 1] = { away = away, name = names[index] } end
  end
  if #near == 0 then return end
  TableSort(near, function(left, right)
    if left.away ~= right.away then return left.away < right.away end
    return left.name < right.name
  end)

  local result = {}
  for index = 1, MathMin(#near, MostGuesses) do
    result[index] = near[index].name
  end
  return listed(result)
end

SongbookNames.guess = guess

---What a condition is called when a songbook is written.
---@param spec S3maphoreConditionSpec
---@return string
function SongbookNames.condition(spec)
  local names = ConditionNames[spec.id]
  return names and names[1] or wordsOf(spec.id)
end

---@return string[]
function SongbookNames.conditions()
  local result = {}
  for index = 1, #Registry.ordered do
    result[index] = SongbookNames.condition(Registry.ordered[index])
  end
  result[#result + 1] = Opposites.cellIsExterior[1]
  result[#result + 1] = 'Tileset'
  TableSort(result)
  return result
end

---@type table<string, { spec: S3maphoreConditionSpec, isOpposite: boolean }>?
local conditions

---The condition a key stands for.
---@param name string
---@return S3maphoreConditionSpec? spec
---@return boolean? isOpposite
function SongbookNames.findCondition(name)
  if not conditions then
    conditions = {}
    for index = 1, #Registry.ordered do
      local spec = Registry.ordered[index]
      conditions[keyOf(spec.id)] = { isOpposite = false, spec = spec }
    end
    ---@param byId table<string, string[]>
    ---@param isOpposite boolean
    ---@return nil
    local function add(byId, isOpposite)
      for index = 1, #Registry.ordered do
        local spec = Registry.ordered[index]
        local names = byId[spec.id] or {}
        for position = 1, #names do
          local key = keyOf(names[position])
          conditions[key] = conditions[key] or { isOpposite = isOpposite, spec = spec }
        end
      end
    end
    add(ConditionNames, false)
    add(Opposites, true)
  end

  local found = conditions[keyOf(name)]
  if found then return found.spec, found.isOpposite end
end

---Whether a key can stand for a condition by itself, as in "- in combat".
---@param name string
---@return boolean
function SongbookNames.isYesNo(name)
  local spec = SongbookNames.findCondition(name)
  if not spec then return false end
  return spec.valueType == 'boolean' or spec.kind == 'rule' and #spec.arguments == 0
end

---@type table<string, S3maphoreSongbookOptions>
local options = {}

---@param index table<string, string[]>
---@param key string
---@param value string
---@return nil
local function note(index, key, value)
  if key == '' then return end
  index[key] = index[key] or {}
  index[key][#index[key] + 1] = value
end

---@param choices S3maphoreChoice[]
---@return S3maphoreSongbookOptions
local function indexed(choices)
  local result = { byLabel = {}, byValue = {}, exact = {}, labels = {}, values = {} }
  for index = 1, #choices do
    local choice = choices[index]
    note(result.exact, StrLower(choice.value), choice.value)
    note(result.byValue, keyOf(choice.value), choice.value)
    note(result.byLabel, keyOf(choice.label), choice.value)
    result.labels[index], result.values[index] = choice.label, choice.value
  end
  return result
end

---@param spec { choices?: string[], options?: string }
---@return S3maphoreSongbookOptions?
local function optionsOf(spec)
  if not spec.options or HereOnly[spec.options] then return end
  local result = options[spec.options]
  if not result then
    local choices = {}
    if spec.choices then
      for index = 1, #spec.choices do
        local value = spec.choices[index]
        choices[index] = { label = value, value = value }
      end
    else
      choices = Choices.list(spec.options)
    end
    result = indexed(choices)
    -- What another script has still to tell of is asked for again.
    if #choices > 0 then options[spec.options] = result end
  end
  return #result.values > 0 and result or nil
end

---Everything a name stands for: quests can share theirs. Nil when nothing is called that.
---@param spec { choices?: string[], closed?: boolean, options?: string }
---@param name string
---@return string[]? values
---@return string? accepted The names that look like it, or all there are.
function SongbookNames.find(spec, name)
  local known = optionsOf(spec)
  if not known then return { name } end

  local key = keyOf(name)
  local values = known.exact[StrLower(name)] or known.byValue[key] or known.byLabel[key]
  if values then return values end

  local all = #known.labels <= LongestList and listed(known.labels) or nil
  if spec.closed or spec.choices then return nil, all or guess(name, known.labels) end
  return nil, guess(name, known.labels) or guess(name, known.values) or all
end

---@param name string A name of PlaylistPriority.
---@return string
local function priorityName(name)
  return PriorityNames[name] and PriorityNames[name][1] or wordsOf(name)
end

---The number an importance stands for.
---@param name string
---@return number?
function SongbookNames.findPriority(name)
  local key, result = keyOf(name), nil
  for id, value in Next, PlaylistPriority do
    if keyOf(id) == key then return value end
    local names = PriorityNames[id] or {}
    for index = 1, #names do
      if keyOf(names[index]) == key then result = value end
    end
    local hasLabel, label = PCall(Text, StrFormat('Tier_%s', id))
    if hasLabel and keyOf(label) == key then result = result or value end
  end
  return result
end

---@param priority number
---@return string? name Nil when it is between two.
function SongbookNames.priority(priority)
  local result
  for id, value in Next, PlaylistPriority do
    local name = value == priority and priorityName(id)
    if name and (not result or name < result) then result = name end
  end
  return result
end

---@return string[] names The most important first.
function SongbookNames.priorities()
  local tiers = {}
  for id, value in Next, PlaylistPriority do
    tiers[#tiers + 1] = { name = priorityName(id), value = value }
  end
  TableSort(tiers, function(left, right) return left.value < right.value end)
  for index = 1, #tiers do
    tiers[index] = tiers[index].name
  end
  return tiers
end

return SongbookNames
