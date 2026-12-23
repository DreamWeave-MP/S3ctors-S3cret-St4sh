---@module 'doc.s3maphoreTypes'
---@omw-context player

---The names and credits of a playlist and its songs, as a metadata file for someone else.

local Next, StrByte, StrFormat, StrGsub, TableConcat, TableSort, ToString, Type =
  next, string.byte, string.format, string.gsub, table.concat, table.sort, tostring, type

local Order =
  { 'title', 'artist', 'composer', 'album', 'year', 'genre', 'source', 'license', 'description' }

local Escapes = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '', ['\t'] = '\\t' }

---@param character string
---@return string
local function escape(character)
  return Escapes[character] or StrFormat('\\x%02X', StrByte(character))
end

---Every text is quoted, so that none can be read as a number, a list or a comment. A text field
---takes # for the start of a color, and ] could end the comment this is put in.
---@param value string|number
---@return string
local function quoted(value)
  if Type(value) == 'number' then return ToString(value) end
  return StrFormat('"%s"', (StrGsub(value, '[%c"\\#%]]', escape)))
end

---@param lines string[]
---@param name string
---@param details S3maphoreDetails
---@return nil
local function add(lines, name, details)
  lines[#lines + 1] = StrFormat('  %s:', quoted(name))
  for index = 1, #Order do
    local value = details[Order[index]]
    if value ~= nil then
      lines[#lines + 1] = StrFormat('    %s: %s', Order[index], quoted(value))
    end
  end
end

---@param id string
---@param details S3maphoreDetails
---@param songs table<string, S3maphoreDetails> By track path.
---@return string yaml
return function(id, details, songs)
  local named = {}
  for field, value in Next, details do
    named[field] = value
  end
  named.title = named.title or id

  local lines = { 'playlists:' }
  add(lines, id, named)

  local paths = {}
  for path in Next, songs do
    paths[#paths + 1] = path
  end
  TableSort(paths)
  if #paths > 0 then lines[#lines + 1] = 'tracks:' end
  for index = 1, #paths do
    add(lines, paths[index], songs[paths[index]])
  end
  return TableConcat(lines, '\n')
end
