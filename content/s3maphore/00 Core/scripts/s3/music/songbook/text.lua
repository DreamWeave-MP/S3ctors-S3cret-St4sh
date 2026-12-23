---@module 'doc.s3maphoreTypes'
---@omw-context none

---The text of a songbook as entries with a line, a key, a value and the entries under them. It reads
---like YAML, but a tab, a colon in a name or the markup of a book is no mistake, and every entry
---knows the line it is on.

local StrFind, StrFormat, StrGsub, StrLower, StrMatch, StrSub, TableConcat, TableRemove =
  string.find,
  string.format,
  string.gsub,
  string.lower,
  string.match,
  string.sub,
  table.concat,
  table.remove

local BreakTags = { br = true, div = true, p = true }
local StyleTags = { b = true, center = true, font = true, i = true, img = true, u = true }
local Tab, NoBreakSpace = '    ', '\194\160'

---What a text field or a book cannot hold as it is. A field takes # for the start of a color.
local Entities = { amp = '&', gt = '>', lt = '<', num = '#', quot = '"' }
local Escapes = { ['"'] = '&quot;', ['#'] = '&num;', ['<'] = '&lt;', ['>'] = '&gt;' }

local QuotePatterns = { '^"([^"]*)"$', '^\'([^\']*)\'$', '^“(.-)”$' }

local SongbookText = {}

---@param text string
---@return string
local function trim(text) return StrMatch(text, '^%s*(.-)%s*$') end

---@param text string
---@return string
local function decoded(text) return (StrGsub(text, '&(%a+);', Entities)) end

---@param text string
---@return S3maphoreSongbookValue
local function valueOf(text, line)
  for index = 1, #QuotePatterns do
    local inside = StrMatch(text, QuotePatterns[index])
    if inside then return { line = line, quoted = true, text = decoded(inside) } end
  end
  return { line = line, text = decoded(text) }
end

---What follows an `or` that is part of an amount, such as 10 or more.
local AmountWords = {
  above = true,
  below = true,
  fewer = true,
  higher = true,
  less = true,
  lower = true,
  more = true,
}

---What is between separators, leaving alone the ones in quotes.
---@param text string
---@param line integer
---@param words? boolean Whether `or` separates too.
---@param keepsCommas? boolean Whether a comma is part of a name.
---@return S3maphoreSongbookValue[]
local function split(text, line, words, keepsCommas)
  local result, start, position = {}, 1, 1

  ---@param finish integer
  ---@return nil
  local function add(finish)
    local part = trim(StrSub(text, start, finish))
    if part ~= '' then result[#result + 1] = valueOf(part, line) end
  end

  while position <= #text do
    local character = StrSub(text, position, position)
    local closing = character == '"' and StrFind(text, '"', position + 1, true)
    local after = words and StrMatch(text, '^%s[oO][rR]%s+(%a*)', position)
    if closing then
      position = closing
    elseif character == ',' and not keepsCommas then
      add(position - 1)
      start = position + 1
    elseif after and not AmountWords[StrLower(after)] then
      add(position - 1)
      start, position = position + 3, position + 2
    end
    position = position + 1
  end
  add(#text)
  return result
end

---@param entry S3maphoreSongbookEntry
---@param text string
---@return nil
local function setValue(entry, text)
  if text == '' then return end
  local inside = StrMatch(text, '^%[(.*)%]$')
  if inside then
    entry.list, entry.written = split(inside, entry.line), text
    return
  end
  local value = valueOf(text, entry.line)
  entry.quoted, entry.text = value.quoted, value.text
end

---A key and what follows its colon.
---@param text string
---@param isItem boolean In a list a colon without a space after it is part of a name.
---@return string? key
---@return string? value
local function keyOf(text, isItem)
  local key, value = StrMatch(text, '^"([^"]+)"%s*:%s*(.*)$')
  if key then return decoded(key), value end
  if StrMatch(text, '^["\']') then return end

  key, value = StrMatch(text, '^([^:]+):%s+(.*)$')
  if not key then
    key, value = StrMatch(text, isItem and '^([^:]+):()$' or '^([^:]+):(.*)$')
    if isItem and key then value = '' end
  end
  if key then return decoded(trim(key)), value end
end

---@param text string
---@return S3maphoreSongbookEntry root
---@return S3maphoreSongbookValue[] unclear Lines that are neither a key nor part of a list.
function SongbookText.parse(text)
  ---@type S3maphoreSongbookEntry
  local root = { entries = {}, indent = -1, line = 0 }
  local open, unclear = { root }, {}

  ---@param entry S3maphoreSongbookEntry
  ---@return nil
  local function attach(entry)
    local parent = open[#open]
    parent.entries[#parent.entries + 1] = entry
    open[#open + 1] = entry
  end

  ---@param content string
  ---@param line integer
  ---@return nil
  local function read(content, line)
    local space, body = StrMatch(content, '^(%s*)(.-)%s*$')
    if body == '' or StrMatch(body, '^#') or StrMatch(body, '^%-%-%-+$') then return end

    local indent = #space
    local bullet, listed = StrMatch(body, '^([%-*]%s+)(.*)$')
    if not bullet then
      bullet, listed = StrMatch(body, '^(%-)([^%d].*)$')
    end
    if body == '-' then
      bullet, listed = body, ''
    end
    local key, value = keyOf(listed or body, bullet ~= nil)
    local isItem = bullet ~= nil or key == nil

    -- A list may start right below its key, without spaces of its own.
    local parent = open[#open]
    while
      parent.indent > indent
      or parent.indent == indent
        and (parent.isItem or not isItem or parent.text ~= nil or parent.list ~= nil)
    do
      TableRemove(open)
      parent = open[#open]
    end

    if isItem then
      if not bullet and parent == root then
        unclear[#unclear + 1] = { line = line, text = body }
        return
      end
      local item = { entries = {}, indent = indent, isItem = true, line = line }
      setValue(item, listed or body)
      attach(item)
    end
    if key then
      local entry = {
        entries = {},
        indent = indent + #(bullet or ''),
        inline = bullet ~= nil,
        key = key,
        line = line,
      }
      setValue(entry, value or '')
      attach(entry)
    end
  end

  text = StrGsub(StrGsub(text, '\r\n?', '\n'), NoBreakSpace, ' ')
  local line = 0
  for written in StrFormat('%s\n', text):gmatch '(.-)\n' do
    line = line + 1
    local plain = StrGsub(written, '\t', Tab)
    plain = StrGsub(plain, '</?(%a+)[^<>]*>', function(tag)
      tag = StrLower(tag)
      return BreakTags[tag] and '\n' or StyleTags[tag] and '' or nil
    end)
    for part in StrFormat('%s\n', plain):gmatch '(.-)\n' do
      read(part, line)
    end
  end
  return root, unclear
end

---Everything an entry lists: what is after its colon, and the items under it.
---@param entry S3maphoreSongbookEntry
---@param keeps? 'commas'|'all' What does not separate names on the line of the key.
---@return S3maphoreSongbookValue[]
function SongbookText.values(entry, keeps)
  local result = {}
  if entry.list then
    for index = 1, #entry.list do
      result[index] = entry.list[index]
    end
  elseif entry.text and (keeps == 'all' or entry.quoted) then
    result[1] = { line = entry.line, quoted = entry.quoted, text = entry.text }
  elseif entry.text then
    result = split(entry.text, entry.line, true, keeps == 'commas')
  end

  for index = 1, #entry.entries do
    local item = entry.entries[index]
    if item.isItem and item.list then
      for position = 1, #item.list do
        result[#result + 1] = item.list[position]
      end
    elseif item.isItem and item.text then
      result[#result + 1] = { line = item.line, quoted = item.quoted, text = item.text }
    end
  end
  return result
end

---What is under an entry that is not on its list: a line with a key, or anything under an item.
---@param entry S3maphoreSongbookEntry
---@param isSingle? boolean It has no list.
---@return S3maphoreSongbookEntry[]
function SongbookText.strays(entry, isSingle)
  local result = {}
  for index = 1, #entry.entries do
    local child = entry.entries[index]
    if child.key and not child.inline or child.isItem and isSingle then
      result[#result + 1] = child
    elseif child.isItem then
      for position = 1, #child.entries do
        local below = child.entries[position]
        if not below.inline then result[#result + 1] = below end
      end
    end
  end
  return result
end

---A text that goes on over the lines below its key, whatever is on them.
---@param entry S3maphoreSongbookEntry
---@return string?
function SongbookText.prose(entry)
  local parts = { entry.text or entry.written }

  ---@param entries S3maphoreSongbookEntry[]
  ---@return nil
  local function add(entries)
    for index = 1, #entries do
      local child = entries[index]
      local said = child.text or child.written
      if child.key and not child.inline then
        said = StrFormat('%s: %s', child.key, said or '')
      elseif child.inline then
        said = nil
      end
      parts[#parts + 1] = said
      add(child.entries)
    end
  end

  add(entry.entries)
  return #parts > 0 and TableConcat(parts, ' ') or nil
end

---The entries under one that have a key of their own.
---@param entry S3maphoreSongbookEntry
---@return S3maphoreSongbookEntry[]
function SongbookText.keyed(entry)
  local result = {}
  for index = 1, #entry.entries do
    local child = entry.entries[index]
    if child.key and not child.inline then result[#result + 1] = child end
  end
  return result
end

---A name as a songbook holds it, in quotes when it would be read as something else. It is on one line,
---whatever it had in it.
---@param text string
---@return string
function SongbookText.written(text)
  text = StrGsub(text, '%c+', ' ')
  local escaped = StrGsub(text, '&(%a+;)', '&amp;%1')
  escaped = StrGsub(escaped, '["#<>]', Escapes)
  local isPlain = StrMatch(text, '^[%w\128-\255][%w\128-\255 _/.\'()&!%-]*$')
    and not StrMatch(text, '%s$')
    and not StrMatch(text, '^[Nn][Oo][Tt]%s')
    and not StrMatch(text, '%s[Oo][Rr]%s')
  return isPlain and escaped or StrFormat('"%s"', escaped)
end

return SongbookText
