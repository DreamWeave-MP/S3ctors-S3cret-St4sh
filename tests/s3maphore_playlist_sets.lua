---@omw-context none

---Every playlist that ships belongs to a set, and every set says what a player has to know.

local StrFormat = string.format

-- Luau has no files to read, and the sets are the same on both runtimes.
if not io then
  print 'S3maphore playlist set tests skipped: no file access'
  return
end

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_playlist_sets%.lua$' or '.'

-- These play the game's own music, and are always there.
local BuiltIn = { ['builtin_metadata.yaml'] = true }

-- Credits for songs that playlists of several sets share.
local OnlyTracks = {
  ['captaincreepy_metadata.yaml'] = true,
  ['morrow_winds_of_resdanya_metadata.yaml'] = true,
}

---@type table<string, string[]>
local Files = {
  ['00 Core'] = {
    'better_music_system_redone_metadata.yaml',
    'builtin_metadata.yaml',
    'captaincreepy_metadata.yaml',
    'daggerfall_guild_themes_metadata.yaml',
    'elder_scrolls_adventures_redguard_metadata.yaml',
    'general_dungeon_metadata.yaml',
    'inns_and_taverns_metadata.yaml',
    'morrow_winds_of_resdanya_metadata.yaml',
    'muse_almalexia_metadata.yaml',
    'muse_ashlanders_metadata.yaml',
    'muse_cavern_of_the_incarnate_metadata.yaml',
    'muse_caves_metadata.yaml',
    'muse_daedric_metadata.yaml',
    'muse_dwemer_metadata.yaml',
    'muse_empire_metadata.yaml',
    'muse_hlaalu_metadata.yaml',
    'muse_mournhold_and_solstheim_metadata.yaml',
    'muse_mournhold_metadata.yaml',
    'muse_redoran_metadata.yaml',
    'muse_regions_metadata.yaml',
    'muse_sixth_house_metadata.yaml',
    'muse_telvanni_metadata.yaml',
    'muse_temple_metadata.yaml',
    'muse_tombs_metadata.yaml',
    'muse_vampire_metadata.yaml',
    'muse_vivec_metadata.yaml',
    'muse_vivec_palace_metadata.yaml',
    'nordic_lands_metadata.yaml',
    'project_cyrodiil_metadata.yaml',
    'provincial_metadata.yaml',
    'secrets_of_the_crystal_city_metadata.yaml',
    'tamriel_rebuilt_metadata.yaml',
    'vindsvept_solstheim_metadata.yaml',
  },
  ['01 Starwind'] = {
    'rickoff_metadata.yaml',
    'sounds_of_starwind_metadata.yaml',
  },
  ['02 Songbook of the North'] = {
    'songbook_of_the_north_metadata.yaml',
  },
}

---The set at the top of a metadata file, which is written one field to a line.
---@param text string
---@return table<string, string>? set
---@return string? joined The ID of a set another file describes
local function readSet(text)
  local joined = text:match '^set: ([%w%-]+)\n'
  if joined then return nil, joined end

  local block = text:match '^set:\n(.-)\n\n'
  if not block then return end
  local set = {}
  for name, value in block:gmatch '  (%a+): ([^\n]+)' do
    set[name] = value:match '^"(.*)"$' or value
  end
  return set
end

local sets, members = {}, {}
for module, names in next, Files do
  for index = 1, #names do
    local name = names[index]
    local handle =
      assert(io.open(StrFormat('%s/content/s3maphore/%s/playlists/%s', root, module, name), 'r'))
    local text = handle:read '*a'
    handle:close()

    local set, joined = readSet(text)
    if set then
      for _, field in next, { 'id', 'title', 'description' } do
        assert(set[field], StrFormat('%s: the set has no %s', name, field))
      end
      local needs = text:match '\n  needs:\n(    .-)\n ? ?%a'
        or text:match '\n  needs:\n(    .-)\n\n'
      assert(
        needs and needs:find '^    %- name: "[^"]+"',
        StrFormat('%s: the set needs nothing', name)
      )
      for link in needs:gmatch 'link: ([^\n]+)' do
        assert(
          link:find '^"https://www%.nexusmods%.com/morrowind/mods/%d+"$',
          StrFormat('%s: %s is not a whole link', name, link)
        )
      end
      assert(not sets[set.id], StrFormat('%s: %s is described twice', name, set.id))
      sets[set.id] = set
    elseif joined then
      members[name] = joined
    else
      assert(BuiltIn[name] or OnlyTracks[name], StrFormat('%s belongs to no set', name))
      assert(
        BuiltIn[name] or text:find '^playlists: {}\n',
        StrFormat('%s has playlists that belong to no set', name)
      )
    end
  end
end

for name, setId in next, members do
  assert(sets[setId], StrFormat('%s joins %s, which nothing describes', name, setId))
end

for id, set in next, sets do
  for other in (set.replaces or ''):gmatch '[%w%-]+' do
    assert(sets[other], StrFormat('%s replaces %s, which nothing describes', id, other))
  end
end

print 'S3maphore playlist set tests passed'
