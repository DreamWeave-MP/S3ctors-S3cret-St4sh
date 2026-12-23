---@module 'doc.s3maphoreTypes'
---@omw-context player

---A playlist as the text of a songbook, for a book in OpenMW-CS.

local Amount = require 'scripts.s3.music.songbook.amount'
---@type InterruptModes
local InterruptMode = require 'scripts.s3.music.enum.interruptMode'
local Names = require 'scripts.s3.music.songbook.names'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Reconciler = require 'scripts.s3.music.playlistReconciler'
local SongbookText = require 'scripts.s3.music.songbook.text'
local Text = require 'scripts.s3.music.text'
local tierOf = require 'scripts.s3.music.playlistTier'

local Error, StrFormat, StrRep, TableConcat, ToString, Type =
  error, string.format, string.rep, table.concat, tostring, type

local Registry, Written = PlaylistConditions.registry, SongbookText.written

-- What is written below. Any other property a playlist has would be lost.
local Properties = {
  active = true,
  cycleTracks = true,
  fadeOut = true,
  fallback = true,
  interruptMode = true,
  playOneTrack = true,
  priority = true,
  randomize = true,
  silenceBetweenTracks = true,
  tracks = true,
}

local Interruptions = {
  [InterruptMode.Me] = 'Give way, like exploration music',
  [InterruptMode.Other] = 'Give way, like battle music',
  [InterruptMode.Never] = 'Finish the song first',
  [InterruptMode.Override] = 'Start at once',
}
local TierInterruptions =
  { Battle = InterruptMode.Other, Explore = InterruptMode.Me, Special = InterruptMode.Never }

local CreditOrder = {
  { 'artist', 'Artist' },
  { 'composer', 'Composer' },
  { 'album', 'Album' },
  { 'year', 'Year' },
  { 'genre', 'Genre' },
  { 'source', 'Source' },
  { 'license', 'License' },
  { 'description', 'Description' },
}

---@param value boolean
---@return string
local function yesNo(value) return value and 'yes' or 'no' end

---@param values string[]
---@return string|string[]
local function names(values)
  if #values == 0 then return '[]' end
  if #values == 1 then return Written(values[1]) end
  local result = {}
  for index = 1, #values do
    result[index] = StrFormat('- %s', Written(values[index]))
  end
  return result
end

---What follows the key of a rule: on its line, or on the ones under it.
---@type table<string, fun(value: any): string|string[]>
local Arguments = {
  count = function(value)
    local range = value.min or value.max
    return {
      StrFormat('%s: %s', Written(value.type), range and Amount.writtenRange(value) or 'any'),
    }
  end,
  grids = function(value)
    if #value == 0 then return '[]' end
    local result = {}
    for index = 1, #value do
      result[index] =
        StrFormat('- %s, %s', Amount.written(value[index].x), Amount.written(value[index].y))
    end
    return result
  end,
  level = function(value)
    local unit = value.mode == 'relative' and 'times yours' or 'levels above yours'
    return StrFormat('%s %s', Amount.writtenRange(value), unit)
  end,
  patterns = function(value)
    local result = names(value.allowed)
    if #value.disallowed == 0 then return result end
    if Type(result) == 'string' then result = { StrFormat('- %s', result) } end
    result[#result + 1] = 'But not:'
    for index = 1, #value.disallowed do
      result[#result + 1] = StrFormat('  - %s', Written(value.disallowed[index]))
    end
    return result
  end,
  ranges = function(value)
    if #value == 0 then return '[]' end
    local result = {}
    for index = 1, #value do
      result[index] =
        StrFormat('%s: %s', Written(value[index].name), Amount.writtenRange(value[index]))
    end
    return result
  end,
  stats = function(value)
    local result = {}
    for _, stat in next, { 'health', 'magicka', 'fatigue' } do
      if value[stat] then
        result[#result + 1] = StrFormat('%s: %s', stat, Amount.writtenRange(value[stat], true))
      end
    end
    return #result > 0 and result or '[]'
  end,
}

---@param lines string[]
---@param depth integer
---@param key string
---@param value string|string[]
---@return nil
local function add(lines, depth, key, value)
  local indent = StrRep('  ', depth)
  if Type(value) == 'string' then
    lines[#lines + 1] = StrFormat('%s%s: %s', indent, key, value)
    return
  end
  lines[#lines + 1] = StrFormat('%s%s:', indent, key)
  for index = 1, #value do
    lines[#lines + 1] = StrFormat('%s  %s', indent, value[index])
  end
end

---@param node S3maphoreConditionNode
---@param spec S3maphoreConditionSpec
---@return string
local function stateValue(node, spec)
  ---@type any
  local value = node.value
  if spec.valueType == 'boolean' then
    value = yesNo(value)
  elseif spec.valueType == 'string' then
    value = Written(value)
  else
    value = Amount.written(value, spec.percent)
    if node.op == 'lt' then return StrFormat('below %s', value) end
    if node.op == 'le' then return StrFormat('%s or less', value) end
    if node.op == 'gt' then return StrFormat('above %s', value) end
    if node.op == 'ge' then return StrFormat('%s or more', value) end
  end
  return node.op == 'ne' and StrFormat('not %s', value) or value
end

---@param lines string[]
---@param depth integer
---@param node S3maphoreConditionNode
---@return nil
local function addCondition(lines, depth, node)
  if node.kind == 'and' or node.kind == 'or' then
    local isAll = node.kind == 'and'
    local key, children = isAll and 'All of' or 'Any of', node.children or {}
    if #children == 0 then return add(lines, depth, key, isAll and 'always' or 'never') end
    add(lines, depth, key, {})
    for index = 1, #children do
      addCondition(lines, depth + 1, children[index])
    end
    return
  end
  if node.child then
    add(lines, depth, 'Not', {})
    return addCondition(lines, depth + 1, node.child)
  end
  if node.kind == 'state' then
    local spec = Registry.states[node.id]
    return add(lines, depth, Names.condition(spec), stateValue(node, spec))
  end

  assert(node.kind == 'rule', 'The code of a playlist file cannot be written out')
  local spec = Registry.rules[node.id]
  local kinds, args = spec.arguments, node.args or {}
  local defaults = spec.defaults or {}
  if #kinds == 0 then return add(lines, depth, Names.condition(spec), 'yes') end
  if kinds[1] == 'hour' then
    return add(lines, depth, Names.condition(spec), StrFormat('%d to %d', args[1], args[2]))
  end
  local tileset = kinds[1] == 'objects' and args[1].tileset
  if tileset and #kinds == 1 then return add(lines, depth, 'Tileset', Written(tileset)) end

  local numbers = {}
  for index = 1, #kinds do
    local kind = kinds[index]
    local default = defaults[kind]
    if default and (index == 1 or args[index] ~= default) then
      add(numbers, 0, Names.words(kind), Amount.written(args[index], default <= 1))
    end
  end
  -- A condition that takes nothing but numbers.
  if defaults[kinds[1]] then return add(lines, depth, Names.condition(spec), numbers) end

  local value = tileset and Written(tileset) or (Arguments[kinds[1]] or names)(args[1])
  if #numbers > 0 then
    if Type(value) == 'string' then value = { StrFormat('- %s', value) } end
    for index = 1, #numbers do
      value[#value + 1] = numbers[index]
    end
  end
  add(lines, depth, Names.condition(spec), value)
end

---@param lines string[]
---@param depth integer
---@param details S3maphoreDetails
---@return nil
local function addCredits(lines, depth, details)
  for index = 1, #CreditOrder do
    local field = CreditOrder[index]
    local value = details[field[1]]
    if value ~= nil then
      add(lines, depth, field[2], Type(value) == 'number' and ToString(value) or Written(value))
    end
  end
end

---@param id string
---@param entry S3maphorePlaylistEditorWorking
---@param source? { playlist: S3maphorePlaylist }
---@param details S3maphoreDetails
---@param songs table<string, S3maphoreDetails> By track path.
---@return string text
return function(id, entry, source, details, songs)
  Reconciler.validateEntry(id, entry)
  local playlist = source and Reconciler.copy(source.playlist) or {}
  for index = 1, #Reconciler.properties do
    local key = Reconciler.properties[index]
    playlist[key] = entry.properties[key]
    if playlist[key] and not Properties[key] then
      Error(Text('SongbookCannotHold', { property = key }), 0)
    end
  end

  local lines = {}
  add(lines, 0, 'Name', Written(id))
  if details.title and details.title ~= id then add(lines, 0, 'Title', Written(details.title)) end
  addCredits(lines, 0, details)

  local priority = playlist.priority
  add(lines, 0, 'Importance', Names.priority(priority) or Amount.written(priority))
  add(lines, 0, 'Shuffle', yesNo(playlist.randomize == true))
  if playlist.cycleTracks == false then add(lines, 0, 'Repeat', 'no') end
  if playlist.playOneTrack then add(lines, 0, 'Play one song only', 'yes') end
  if playlist.active == false then add(lines, 0, 'Enabled', 'no') end
  if playlist.fadeOut then add(lines, 0, 'Fade out', Amount.written(playlist.fadeOut)) end

  local mode = playlist.interruptMode
  if mode and mode ~= TierInterruptions[tierOf(priority)] then
    add(lines, 0, 'When another could play', Interruptions[mode])
  end

  local silence = playlist.silenceBetweenTracks
  if silence then
    add(
      lines,
      0,
      'Silence between songs',
      Amount.writtenRange { max = silence.max or 30, min = silence.min or 0 }
    )
    if silence.chance then
      add(lines, 0, 'Silence how often', Amount.written(silence.chance, true))
    end
  end

  local fallback = playlist.fallback
  if fallback then
    local lenders = {}
    for _, key in next, { 'playlists', 'tracks' } do
      for index = 1, fallback[key] and #fallback[key] or 0 do
        lenders[#lenders + 1] = StrFormat('- %s', Written(fallback[key][index]))
      end
    end
    if #lenders > 0 then add(lines, 0, 'Borrow songs from', lenders) end
    if fallback.playlistChance then
      add(lines, 0, 'Borrow how often', Amount.written(fallback.playlistChance, true))
    end
  end

  local root = PlaylistConditions.deserialize(entry.condition)
  if root.kind == 'and' and #root.children ~= 1 then
    add(lines, 0, 'When', #root.children == 0 and 'always' or {})
    for index = 1, #root.children do
      addCondition(lines, 1, root.children[index])
    end
  elseif root.kind == 'or' and #root.children == 0 then
    add(lines, 0, 'When', 'never')
  else
    add(lines, 0, 'When', {})
    addCondition(lines, 1, root)
  end

  add(lines, 0, 'Songs', #playlist.tracks == 0 and '[]' or {})
  for index = 1, #playlist.tracks do
    local track = playlist.tracks[index]
    lines[#lines + 1] = StrFormat('  - %s', Written(track))
    local song = songs[track]
    if song then
      if song.title then add(lines, 2, 'Title', Written(song.title)) end
      addCredits(lines, 2, song)
    end
  end

  lines[#lines + 1] = ''
  return TableConcat(lines, '\n')
end
