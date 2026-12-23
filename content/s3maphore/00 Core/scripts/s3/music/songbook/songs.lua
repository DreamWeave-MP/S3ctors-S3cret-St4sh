---@module 'doc.s3maphoreTypes'
---@omw-context player

---The songs a songbook lists: files, folders, and names with a * in them, with credits under them.

local vfs = require 'openmw.vfs'

local Names = require 'scripts.s3.music.songbook.names'
local SongbookText = require 'scripts.s3.music.songbook.text'
local Text = require 'scripts.s3.music.text'
local musicUtil = require 'scripts.s3.music.util'

local FileExists, Next, StrFind, StrFormat, StrGsub, StrLower, StrMatch, StrSub, ToNumber =
  vfs.fileExists,
  next,
  string.find,
  string.format,
  string.gsub,
  string.lower,
  string.match,
  string.sub,
  tonumber

local SongbookSongs = {}

---The details of a playlist or song that can be written, by the key they are written under.
---@type table<string, string>
local Credits = {}
for _, field in
  Next,
  { 'album', 'artist', 'composer', 'description', 'genre', 'license', 'source', 'title', 'year' }
do
  Credits[Names.key(field)] = field
end

---Take in a credit such as "Artist: Jeremy Soule".
---@param entry S3maphoreSongbookEntry
---@param details S3maphoreDetails
---@param report S3maphoreSongbookReport
---@return boolean? isCredit Nil when the key is another one.
---@return boolean? ok
function SongbookSongs.readCredit(entry, details, report)
  local field = Credits[Names.key(entry.key or '')]
  if not field then return end

  -- A long description can go on over several lines.
  local text = entry.text
  for index = 1, #entry.entries do
    local more = entry.entries[index]
    if more.text and more.isItem then
      text = text and StrFormat('%s %s', text, more.text) or more.text
    end
  end
  local value = field == 'year' and ToNumber(text) or field ~= 'year' and text or nil
  if value then
    details[field] = value
    return true, true
  end
  report(entry.line, text and Text('SongbookBadValue', {
    key = entry.key,
    takes = Text 'SongbookTakesNumber',
    value = text,
  }) or Text('SongbookNoValue', { key = entry.key, takes = Text 'SongbookTakesText' }))
  return true, false
end

---@param path string
---@return string[] tracks
---@return boolean isFile
local function find(path)
  if StrFind(path, '*', 1, true) then
    local folder = StrLower(StrMatch(path, '^[^*]*'))
    local pattern = StrGsub(StrGsub(StrLower(path), '[%^$().%[%]+%-?%%]', '%%%0'), '%*+', '.*')
    pattern = StrFormat('^%s$', pattern)

    local found, result = musicUtil.getTracksFromDirectory(folder), {}
    for index = 1, #found do
      if StrMatch(found[index], pattern) then result[#result + 1] = found[index] end
    end
    return result, false
  end

  if musicUtil.isTrack(path) then return { path }, true end
  local name = StrLower(StrGsub(path, '/+$', ''))
  local tracks = musicUtil.getTracksFromDirectory(StrFormat('%s/', name))
  if #tracks == 0 and name ~= 'music' then
    -- The name of a song without its extension.
    tracks = musicUtil.getTracksFromDirectory(StrFormat('%s.', name))
  end
  return tracks, false
end

---@param written string
---@return string
local function pathOf(written)
  local path = StrGsub(StrGsub(written, '\\', '/'), '^%.?/+', '')
  local below = StrMatch(StrLower(path), '^data files/()')
  if below then path = StrSub(path, below) end
  return StrLower(path) == 'music' and 'music/' or musicUtil.trackPath(path)
end

---@param entry S3maphoreSongbookEntry
---@param songs table<string, S3maphoreDetails> What is said of each song, by path.
---@param report S3maphoreSongbookReport
---@return string[]? tracks
function SongbookSongs.read(entry, songs, report)
  local result, listed, ok = {}, {}, true

  ---@param value S3maphoreSongbookValue
  ---@param below? S3maphoreSongbookEntry[] The credits under it.
  ---@return nil
  local function add(value, below)
    local tracks, isFile = find(pathOf(value.text))
    if #tracks == 0 or isFile and not FileExists(tracks[1]) then
      report(value.line, Text('SongbookNoSong', { song = value.text }))
    end

    local details = {}
    for index = 1, below and #below or 0 do
      ---@cast below -nil
      local credit = below[index]
      if not credit.inline then
        local isCredit, isRead = SongbookSongs.readCredit(credit, details, report)
        if not isCredit then
          report(
            credit.line,
            Text(
              'SongbookMisplaced',
              { inside = value.text, key = credit.key or credit.text or '' }
            )
          )
        end
        ok = ok and isCredit == true and isRead == true
      end
    end

    for index = 1, #tracks do
      local track = tracks[index]
      local key = StrLower(track)
      -- A folder adds what is not there yet.
      if isFile or not listed[key] then
        listed[key] = true
        result[#result + 1] = track
        if Next(details) ~= nil then
          songs[track] = songs[track] or {}
          for field, detail in Next, details do
            if #tracks == 1 or field ~= 'title' then songs[track][field] = detail end
          end
        end
      end
    end
  end

  local isListed = entry.text ~= nil or entry.list ~= nil
  local values = SongbookText.values(
    { entries = {}, line = entry.line, list = entry.list, text = entry.text },
    true
  )
  for index = 1, #values do
    add(values[index])
  end
  for index = 1, #entry.entries do
    local item = entry.entries[index]
    if item.isItem and item.list then
      values = SongbookText.values(item)
      for position = 1, #values do
        add(values[position])
      end
      isListed = true
    elseif item.isItem and item.text then
      add({ line = item.line, text = item.text }, item.entries)
      isListed = true
    elseif item.key then
      report(item.line, Text('SongbookMisplaced', { inside = entry.key, key = item.key }))
      ok = false
    end
  end

  if not isListed then
    return report(
      entry.line,
      Text('SongbookNoValue', { key = entry.key, takes = Text 'SongbookTakesSongs' })
    )
  end
  return ok and result or nil
end

return SongbookSongs
