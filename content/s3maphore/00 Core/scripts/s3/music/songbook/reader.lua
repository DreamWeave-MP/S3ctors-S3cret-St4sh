---@module 'doc.s3maphoreTypes'
---@omw-context player

---A songbook's text as playlists like any playlist file has. A mistake that leaves in doubt when or
---how a playlist plays keeps that playlist out; every other one is said, and the playlist plays.

local Amount = require 'scripts.s3.music.songbook.amount'
local Conditions = require 'scripts.s3.music.songbook.conditions'
---@type InterruptModes
local InterruptMode = require 'scripts.s3.music.enum.interruptMode'
local Names = require 'scripts.s3.music.songbook.names'
local PlaylistPriority = require 'doc.playlistPriority'
local Registry = require 'scripts.s3.music.playlistConditions.registry'
local SongbookText = require 'scripts.s3.music.songbook.text'
local Songs = require 'scripts.s3.music.songbook.songs'
local Text = require 'scripts.s3.music.text'
local tierOf = require 'scripts.s3.music.playlistTier'

local StrGsub, StrLower, StrMatch, ToNumber = string.gsub, string.lower, string.match, tonumber

---@type table<string, InterruptMode|false> False leaves it to the importance.
local Interruptions = {
  battle = InterruptMode.Other,
  exploration = InterruptMode.Me,
  ['finish the song'] = InterruptMode.Never,
  ['finish the song first'] = InterruptMode.Never,
  ['give way'] = false,
  ['give way like battle music'] = InterruptMode.Other,
  ['give way like exploration music'] = InterruptMode.Me,
  ['start at once'] = InterruptMode.Override,
}

---@param field 'active'|'cycleTracks'|'playOneTrack'|'randomize'
---@return S3maphoreSongbookField
local function yesNo(field)
  return function(entry, sheet, report)
    local value = entry.text and Conditions.yesNo(entry.text)
    if value == nil then return Conditions.refuse(entry, report, 'SongbookTakesYesNo') end
    sheet.playlist[field] = value
    return true
  end
end

---@param entry S3maphoreSongbookEntry
---@return S3maphoreSongbookRange?
local function seconds(entry)
  local text = StrGsub(StrLower(entry.text or ''), '%s*seconds?$', '')
  local range = Amount.range(text)
  if not range or range.isPercent or range.minOpen or range.maxOpen then return end
  return (range.min or range.max or -1) >= 0 and range or nil
end

---@param entry S3maphoreSongbookEntry
---@return number?
local function chance(entry)
  local range = Amount.range(entry.text or '')
  if not range or not range.min or range.min ~= range.max then return end
  local share = Amount.shares(range).min
  return share >= 0 and share <= 1 and share or nil
end

---What a songbook says of a playlist, and how each is read. Every one is false or nil when it could
---not be.
---@type table<string, S3maphoreSongbookField>
local Fields = {
  name = function(entry, sheet, report)
    if not entry.text then return Conditions.refuse(entry, report, 'SongbookTakesText') end
    if entry.text == 'Special' then return report(entry.line, Text 'ProblemReservedName') end
    sheet.playlist.id = entry.text
    return true
  end,

  songs = function(entry, sheet, report)
    sheet.playlist.tracks = Songs.read(entry, sheet.songs, report)
    return sheet.playlist.tracks ~= nil
  end,

  importance = function(entry, sheet, report)
    local text = entry.text or ''
    local name, offset = StrMatch(text, '^(.-)%s*([+-]%s*%d+)$')
    offset = offset and ToNumber((StrGsub(offset, '%s', '')))
    local priority = ToNumber(text) or Names.findPriority(text)
    if not priority and offset then
      local tier = Names.findPriority(name)
      priority = tier and tier + offset
    end
    if
      not priority
      or priority ~= priority
      or priority > PlaylistPriority.Explore and priority ~= PlaylistPriority.Never
    then
      report(
        entry.line,
        Text('SongbookImportance', { accepted = Names.listed(Names.priorities()), value = text })
      )
      return
    end
    sheet.playlist.priority = priority
    return true
  end,

  when = function(entry, sheet, report)
    sheet.playlist.condition = Conditions.read(entry, report)
    return sheet.playlist.condition ~= nil
  end,

  enabled = yesNo 'active',
  playOne = yesNo 'playOneTrack',
  ['repeat'] = yesNo 'cycleTracks',
  shuffle = yesNo 'randomize',

  fadeOut = function(entry, sheet, report)
    local range = seconds(entry)
    if not range or range.min ~= range.max then
      return Conditions.refuse(entry, report, 'SongbookTakesSeconds')
    end
    sheet.playlist.fadeOut = range.min
    return true
  end,

  interruption = function(entry, sheet, report)
    local mode = Interruptions[StrGsub(StrLower(entry.text or ''), '%p', '')]
    if mode == nil then return Conditions.refuse(entry, report, 'SongbookTakesInterruption') end
    if mode then sheet.playlist.interruptMode = mode end
    return true
  end,

  silence = function(entry, sheet, report)
    local text = StrLower(entry.text or '')
    local range = seconds(entry)
    if text == 'no' or text == 'none' then range = { max = 0, min = 0 } end
    if not range or not range.max then
      return Conditions.refuse(entry, report, 'SongbookTakesSilence')
    end
    sheet.silence.min, sheet.silence.max = range.min or 0, range.max
    return true
  end,

  silenceChance = function(entry, sheet, report)
    sheet.silence.chance = chance(entry)
    if sheet.silence.chance then return true end
    return Conditions.refuse(entry, report, 'SongbookTakesPercent')
  end,

  borrow = function(entry, sheet, report)
    local values = SongbookText.values(entry, 'all')
    if #values == 0 then return Conditions.refuse(entry, report, 'SongbookTakesPlaylists') end
    for index = 1, #values do
      local tracks = Songs.borrowed(values[index], report)
      local kind = tracks and 'tracks' or 'playlists'
      local lenders = sheet.fallback[kind] or {}
      sheet.fallback[kind] = lenders

      tracks = tracks or { values[index].text }
      for position = 1, #tracks do
        lenders[#lenders + 1] = tracks[position]
      end
    end
    return Conditions.noOthers(entry, report)
  end,

  borrowChance = function(entry, sheet, report)
    sheet.fallback.playlistChance = chance(entry)
    if sheet.fallback.playlistChance then return true end
    return Conditions.refuse(entry, report, 'SongbookTakesPercent')
  end,
}

---The first is the one an exported playlist has.
---@type table<string, string[]>
local FieldNames = {
  borrow = { 'Borrow songs from', 'Borrow from', 'Borrow' },
  borrowChance = { 'Borrow how often', 'Borrow chance' },
  enabled = { 'Enabled', 'Active' },
  fadeOut = { 'Fade out', 'Fade' },
  importance = { 'Importance', 'Priority' },
  interruption = { 'When another could play', 'Interruption' },
  name = { 'Name', 'Playlist' },
  playOne = { 'Play one song only', 'Play one song', 'One song' },
  ['repeat'] = { 'Repeat', 'Loop' },
  shuffle = { 'Shuffle', 'Random' },
  silence = { 'Silence between songs', 'Silence' },
  silenceChance = { 'Silence how often', 'Silence chance' },
  songs = { 'Songs', 'Tracks', 'Music' },
  when = { 'When', 'Plays when', 'Conditions' },
}
local Required = { 'name', 'songs', 'importance', 'when' }
local Accepted = {
  'Name',
  'Title',
  'Songs',
  'Importance',
  'When',
  'Shuffle',
  'Repeat',
  'Play one song only',
  'Enabled',
  'Fade out',
  'Silence between songs',
  'Silence how often',
  'When another could play',
  'Borrow songs from',
  'Borrow how often',
  'Description',
  'Artist',
  'Composer',
  'Album',
  'Year',
  'Genre',
  'Source',
  'License',
}

---@type table<string, string>
local FieldByKey = {}
for field, names in next, FieldNames do
  for index = 1, #names do
    FieldByKey[Names.key(names[index])] = field
  end
end

---Fields that have more than one value under them.
local HasLines = { borrow = true, songs = true, when = true }

---Whether the condition can only be true while fighting, or only while not.
---@param node S3maphoreConditionNode
---@param isOpposite? boolean Whether it is what must not be true.
---@return boolean? inCombat Nil when it does not say.
local function combatOf(node, isOpposite)
  if node.child then return combatOf(node.child, not isOpposite) end
  if node.kind == 'state' and (node.id == 'isInCombat' or node.id == 'isExploring') then
    local isTrue = (node.value == (node.op == 'eq')) ~= (isOpposite == true)
    return isTrue == (node.id == 'isInCombat')
  end
  if node.kind == 'rule' and Registry.rules[node.id].question == 'Fighting' and not isOpposite then
    return true
  end

  -- One of them is enough where all have to be true. Where any will do, they have to agree.
  local children, needsAll = node.children or {}, (node.kind == 'and') ~= (isOpposite == true)
  local agreed
  for index = 1, #children do
    local inCombat = combatOf(children[index], isOpposite)
    if needsAll and inCombat ~= nil then return inCombat end
    if not needsAll and (inCombat == nil or index > 1 and inCombat ~= agreed) then return end
    agreed = inCombat
  end
  return agreed
end

---@param entries S3maphoreSongbookEntry[]
---@param report S3maphoreSongbookReport
---@return S3maphoreSongbookPlaylist?
local function readPlaylist(entries, report)
  ---@type S3maphoreSongbookPlaylist
  local sheet = {
    details = {},
    fallback = {},
    line = entries[1].line,
    playlist = { id = '', priority = PlaylistPriority.Explore, randomize = true },
    silence = {},
    songs = {},
  }
  local lines, creditLines, ok = {}, {}, true

  for index = 1, #entries do
    local entry = entries[index]
    local key = Names.key(entry.key)
    local field = FieldByKey[key]
    local isCredit, isRead = Songs.readCredit(entry, sheet.details, creditLines, report)
    if isCredit then
      isRead = isRead == true
    elseif not field then
      if Names.findCondition(entry.key) then
        report(entry.line, Text('SongbookUnderWhen', { key = entry.key }))
      else
        report(
          entry.line,
          Text('SongbookUnknownKey', {
            accepted = Names.guess(entry.key, Accepted) or Names.listed(Accepted),
            key = entry.key,
          })
        )
      end
    elseif lines[field] then
      report(entry.line, Text('SongbookTwice', { first = lines[field], key = entry.key }))
    else
      lines[field] = entry.line
      isRead = (HasLines[field] or Conditions.isSingle(entry, report))
        and Fields[field](entry, sheet, report)
    end
    ok = ok and isRead == true
  end

  for index = 1, #Required do
    local field = Required[index]
    if not lines[field] then
      report(sheet.line, Text('SongbookMissing', { key = FieldNames[field][1] }))
      ok = false
    end
  end
  if not ok then return end

  local playlist = sheet.playlist
  if next(sheet.silence) ~= nil then playlist.silenceBetweenTracks = sheet.silence end
  if next(sheet.fallback) ~= nil then playlist.fallback = sheet.fallback end
  -- One that never plays by itself has no kind to take this from.
  if playlist.priority == PlaylistPriority.Never and not playlist.interruptMode then
    playlist.interruptMode = InterruptMode.Me
  end

  local tier, inCombat = tierOf(playlist.priority), combatOf(playlist.condition)
  if playlist.priority ~= PlaylistPriority.Never then
    if inCombat == true and tier == 'Explore' then
      report(lines.importance, Text 'SongbookNeedsBattle')
    elseif inCombat == false and tier == 'Battle' then
      report(lines.importance, Text 'SongbookNoBattle')
    end
  end
  return sheet
end

local SongbookReader = { FieldNames = FieldNames }

---@param text string
---@param report S3maphoreSongbookReport
---@return S3maphoreSongbookPlaylist[]
function SongbookReader.read(text, report)
  local root, unclear = SongbookText.parse(text)
  for index = 1, #unclear do
    report(unclear[index].line, Text('SongbookUnclear', { text = unclear[index].text }))
  end

  -- Each name is the start of another playlist.
  local parts, part, isNamed, isClear = {}, {}, false, #unclear == 0

  ---@param entry S3maphoreSongbookEntry
  ---@return nil
  local function add(entry)
    if not entry.key then
      report(entry.line, Text('SongbookUnclear', { text = entry.text or entry.written or '-' }))
      isClear = false
      return
    end

    local isName = FieldByKey[Names.key(entry.key)] == 'name'
    if isName and isNamed then
      parts[#parts + 1], part = part, {}
    end
    isNamed = isNamed or isName
    part[#part + 1] = entry
  end

  for index = 1, #root.entries do
    local entry = root.entries[index]
    if entry.isItem and #entry.entries > 0 then
      -- A dash in front of a key is one too many, and no harm.
      for position = 1, #entry.entries do
        add(entry.entries[position])
      end
    else
      add(entry)
    end
  end
  if #part > 0 then parts[#parts + 1] = part end
  if #parts == 0 and isClear then report(1, Text 'SongbookEmpty') end

  local result = {}
  for index = 1, #parts do
    -- What could not be read may belong to any playlist of the book.
    local sheet = readPlaylist(parts[index], report)
    if sheet and isClear then result[#result + 1] = sheet end
  end
  return result
end

return SongbookReader
