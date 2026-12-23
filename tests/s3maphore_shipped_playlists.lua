---@omw-context none

---Every playlist that ships belongs to an add-on, and says when it plays in a form the playlist
---window can show. The file the window writes for it says the same.

local StrFormat = string.format

-- Luau has no files to read, and the playlists are the same on both runtimes.
if not io then
  print 'S3maphore shipped playlist tests skipped: no file access'
  return
end

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_shipped_playlists%.lua$' or '.'
local core = StrFormat('%s/content/s3maphore/00 Core/', root)
package.path = StrFormat('%s?.lua;%s?/init.lua;%s', core, core, package.path)

local PlaylistConditions = require 'scripts.s3.music.playlistConditions'

local Environment = setmetatable({
  When = require 'scripts.s3.music.playlistConditions.when',
  Tilesets = require 'doc.tilesets',
  PlaylistPriority = require 'doc.playlistPriority',
  INTERRUPT = { Me = 0, Other = 1, Never = 2, Override = 3 },
  Playback = { state = {}, rules = {} },
}, { __index = _G })

---@param code string
---@param name string
---@return any
local function run(code, name) return setfenv(assert(loadstring(code, name)), Environment)() end

local listing =
  assert(io.popen(StrFormat('ls \'%s/content/s3maphore\'/*/playlists/*.lua', root), 'r'))
-- The playlists that are in a set, by lowercase ID.
local grouped = {}
-- What every playlist is called, to tell them apart in the list.
local titled = {}
local metadata =
  assert(io.popen(StrFormat('ls \'%s/content/s3maphore\'/*/playlists/*.yaml', root), 'r'))
for path in metadata:lines() do
  local handle = assert(io.open(path, 'r'))
  local text = handle:read '*a'
  handle:close()
  local names = text:find '^set:' and text:match '\nplaylists:(\n.*)' or ''
  names = names:match '^(.-)\ntracks:' or names
  for line in names:gmatch '[^\n]+' do
    local title = line:match 'title: "([^"]+)"' or line:match '^  "[^"]+": "([^"]+)"'
    if title then
      assert(not titled[title], StrFormat('two playlists are called %s', title))
      titled[title] = path
    end
  end
  for _, pattern in ipairs { '\n  "([^"\n]+)":', '\n  ([^%s"][^\n:]*):' } do
    for id in names:gmatch(pattern) do
      grouped[id:lower()] = true
    end
  end
end
metadata:close()

local files, playlists = 0, 0
for path in listing:lines() do
  local handle = assert(io.open(path, 'r'))
  local code = handle:read '*a'
  handle:close()
  files = files + 1

  for index, playlist in ipairs(run(code, StrFormat('@%s', path))) do
    local name = StrFormat('%s, playlist %d (%s)', path:match '[^/]+$', index, playlist.id)
    assert(playlist.condition, StrFormat('%s has no condition', name))
    assert(grouped[playlist.id:lower()], StrFormat('%s is on no page under Add-ons', name))
    assert(not playlist.isValidCallback, StrFormat('%s has a condition and a callback', name))

    local condition = PlaylistConditions.validate(playlist.condition)
    assert(not PlaylistConditions.usesOwn(condition), StrFormat('%s hides its check', name))
    local written = StrFormat('return %s', PlaylistConditions.source(condition, ''))
    assert(
      PlaylistConditions.emit(run(written, name)) == PlaylistConditions.emit(condition),
      StrFormat('%s does not read back as it was written', name)
    )
    playlists = playlists + 1
  end
end
listing:close()
assert(files > 0 and playlists > 0, 'no playlist files were found')

print(StrFormat('S3maphore shipped playlist tests passed: %d playlists', playlists))
