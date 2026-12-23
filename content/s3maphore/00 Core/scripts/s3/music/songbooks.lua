---@module 'doc.s3maphoreTypes'
---@omw-context player

---Playlists written in books: every Book record whose ID starts with s3m_songbook holds the text of
---one, or of several.

local types = require 'openmw.types'

local LoadProblems = require 'scripts.s3.music.loadProblems'
local MetadataExport = require 'scripts.s3.music.metadataExport'
local MetadataRegistry = require 'scripts.s3.music.musicMetadata'
local Template = require 'scripts.s3.music.songbook.template'
local Text = require 'scripts.s3.music.text'

local Next, PCall, StrFind, StrFormat, StrGsub, StrLower, StrMatch, StrSub, TableSort =
  next,
  pcall,
  string.find,
  string.format,
  string.gsub,
  string.lower,
  string.match,
  string.sub,
  table.sort

local Prefix = 's3m_songbook'

---What a text says, however its lines are broken and spaced.
---@param text string
---@return string
local function bare(text) return (StrGsub(StrGsub(text, '<[^<>]*>', ''), '%s+', '')) end

---@param id string
---@param reason string
---@param line? integer
---@return nil
local function report(id, reason, line)
  LoadProblems.add(
    Text('SongbookName', { id = id }),
    line and Text('SongbookAtLine', { line = line, problem = reason }) or reason
  )
end

---The text of every songbook, in the order of their IDs. The template is only one once it is changed.
---@return { id: string, text: string }[]
local function findBooks()
  local records, result = types.Book.records, {}
  for index = 1, #records do
    local record = records[index]
    local id = StrLower(record.id)
    if StrSub(id, 1, #Prefix) == Prefix then
      local text = record.text or ''
      if bare(text) ~= bare(Template) then result[#result + 1] = { id = id, text = text } end
    elseif StrFind(id, 's3m', 1, true) and StrFind(id, 'songbook', 1, true) then
      report(id, Text('SongbookPrefix', { prefix = Prefix }))
    end
  end
  TableSort(result, function(left, right) return left.id < right.id end)
  return result
end

---Hand on the names and credits as those of a metadata file.
---@param origin string
---@param sheet S3maphoreSongbookPlaylist
---@return nil
local function addDetails(origin, sheet)
  local songs = {}
  for track, details in Next, sheet.songs do
    local known = MetadataRegistry.getDetails('tracks', track, true)
    for field, value in Next, details do
      known[field] = value
    end
    -- What the player calls it is theirs to undo.
    known.title = known.title or StrMatch(track, '([^/\\]+)%.%w+$')
    songs[track] = known
  end
  if Next(songs) == nil and Next(sheet.details) == nil then return end

  local yaml = MetadataExport(sheet.playlist.id, sheet.details, songs)
  local ok, failure = PCall(MetadataRegistry.loadYamlFile, origin, yaml)
  if not ok then LoadProblems.add(origin, Text 'MetadataUnreadable', failure) end
end

---Find the playlists that are borrowed from by what their names look like. One that is not there may
---still come from another source, and is reported once all are.
---@param result S3maphoreSourcedPlaylist[]
---@param ids string[] The playlists there are besides these.
---@return nil
local function findLenders(result, ids)
  local Names = require 'scripts.s3.music.songbook.names'
  local SongbookText = require 'scripts.s3.music.songbook.text'
  local exact, alike = {}, {}

  ---@param id string
  ---@return nil
  local function add(id)
    local key = Names.key(id)
    exact[id], alike[key] = id, alike[key] or id
  end
  for index = 1, #ids do
    add(ids[index])
  end
  for index = 1, #result do
    add(result[index].playlist.id)
  end

  ---@param name string
  ---@return string?
  local function find(name) return exact[name] or alike[Names.key(name)] end

  for index = 1, #result do
    local fallback = result[index].playlist.fallback
    local lenders, found = fallback and fallback.playlists, {}
    for position = 1, lenders and #lenders or 0 do
      ---@cast lenders -nil
      local name = lenders[position]
      local names = find(name) and { { text = name } }
        or SongbookText.values { entries = {}, line = 0, text = name }
      for part = 1, #names do
        found[#found + 1] = find(names[part].text) or names[part].text
      end
    end
    if lenders then
      ---@cast fallback -nil
      fallback.playlists = found
    end
  end
end

---@return S3maphoreSourcedPlaylist[]
local function playlists()
  local books, result = findBooks(), {}
  if #books == 0 then return result end

  -- Most games have no songbook, and need nothing of what reads one.
  local Catalog = require 'scripts.s3.music.playlistCatalog'
  local Reader = require 'scripts.s3.music.songbook.reader'
  local taken = {}

  for index = 1, #books do
    local book = books[index]
    local origin = Text('SongbookName', { id = book.id })
    ---@param line integer
    ---@param reason string
    ---@return nil
    local function reportLine(line, reason) report(book.id, reason, line) end

    local read, sheets = PCall(Reader.read, book.text, reportLine)
    if not read then
      LoadProblems.add(origin, Text 'FileNotRead', sheets)
      sheets = {}
    end
    for position = 1, #sheets do
      local sheet = sheets[position]
      local playlist = sheet.playlist
      if taken[playlist.id] or Catalog.source(playlist.id) then
        reportLine(sheet.line, Text('SongbookNameTaken', { name = playlist.id }))
      else
        taken[playlist.id] = true
        addDetails(origin, sheet)
        result[#result + 1] =
          { origin = origin, owner = StrFormat('songbook/%s', book.id), playlist = playlist }
      end
    end
  end
  findLenders(result, Catalog.ids())
  return result
end

---@type S3maphorePlaylistSource
return { name = 'songbooks', playlists = playlists }
