---@module 'doc.s3maphoreTypes'
---@omw-context player

---The sets that playlists are shipped in, and which of them are switched on. The playlists of a set
---that is off are loaded but never play. A playlist in no set always may.

local Catalog = require 'scripts.s3.music.playlistCatalog'
local MusicManager = require 'scripts.s3.music.musicManager'

local StrLower, TableSort, next, type = string.lower, table.sort, next, type

local Registry = MusicManager.playlistMetadata

local PlaylistSets = {}

-- What the player chose, by set. A set they never touched is as its file has it.
---@type table<string, boolean>
local switches = {}
-- The sets the player was told about: off, with their music installed.
---@type table<string, boolean>
local announced = {}

-- The answer for each playlist, until a switch changes.
---@type table<string, boolean>
local allowed = {}

---@param setId string
---@return boolean
function PlaylistSets.isOn(setId)
  if switches[setId] ~= nil then return switches[setId] end
  local set = Registry.getSet(setId)
  return not set or set.enabled ~= false
end

---Whether a playlist may play, as far as its set goes.
---@param playlistId string
---@return boolean
function PlaylistSets.allows(playlistId)
  local answer = allowed[playlistId]
  if answer ~= nil then return answer end

  -- Not kept for a playlist in no set: the file that puts it in one may not have been read yet.
  local setId = Registry.getPlaylistSet(playlistId)
  if not setId then return true end

  answer = PlaylistSets.isOn(setId)
  allowed[playlistId] = answer
  return answer
end

---@param setId string
---@param on boolean
---@return nil
function PlaylistSets.switch(setId, on)
  if PlaylistSets.isOn(setId) == on then return end
  switches[setId], allowed = on, {}
  Catalog.touch()
end

---The playlists of each set, in order of name.
---@return table<string, S3maphorePlaylist[]>
function PlaylistSets.playlists()
  local bySet = {}
  for id, playlist in next, MusicManager.registeredPlaylists do
    local setId = Registry.getPlaylistSet(id)
    if setId then
      bySet[setId] = bySet[setId] or {}
      bySet[setId][#bySet[setId] + 1] = playlist
    end
  end
  for _, playlists in next, bySet do
    TableSort(
      playlists,
      ---@param left S3maphorePlaylist
      ---@param right S3maphorePlaylist
      ---@return boolean
      function(left, right)
        local leftName = StrLower(Registry.getPlaylistDisplayName(left.id))
        local rightName = StrLower(Registry.getPlaylistDisplayName(right.id))
        if leftName == rightName then return left.id < right.id end
        return leftName < rightName
      end
    )
  end
  return bySet
end

---How many different songs playlists have between them. Only songs that are installed are in them.
---@param playlists? S3maphorePlaylist[]
---@return integer
function PlaylistSets.countSongs(playlists)
  local seen, count = {}, 0
  for index = 1, playlists and #playlists or 0 do
    local tracks = playlists[index].tracks
    for trackIndex = 1, #tracks do
      local track = StrLower(tracks[trackIndex])
      if not seen[track] then
        seen[track], count = true, count + 1
      end
    end
  end
  return count
end

---The sets in order of name, by group and then the sets of a group by theirs.
---@return S3maphorePlaylistSet[]
function PlaylistSets.all()
  local sets = {}
  for _, set in Registry.iterSets() do
    sets[#sets + 1] = set
  end
  TableSort(
    sets,
    ---@param left S3maphorePlaylistSet
    ---@param right S3maphorePlaylistSet
    ---@return boolean
    function(left, right)
      local leftGroup, rightGroup = left.group or left.title, right.group or right.title
      if leftGroup ~= rightGroup then return StrLower(leftGroup) < StrLower(rightGroup) end
      return StrLower(left.title) < StrLower(right.title)
    end
  )
  return sets
end

---The sets whose music another one takes the place of, where both are on and have some.
---@param setId string
---@return S3maphorePlaylistSet[]
function PlaylistSets.replacedBy(setId)
  local set, bySet, replaced = Registry.getSet(setId), PlaylistSets.playlists(), {}
  local ids = set and set.replaces
  for index = 1, ids and #ids or 0 do
    local other = Registry.getSet(ids[index])
    if other and PlaylistSets.isOn(other.id) and PlaylistSets.countSongs(bySet[other.id]) > 0 then
      replaced[#replaced + 1] = other
    end
  end
  return replaced
end

---The sets that are off with their music installed, each only the first time it is asked for.
---@return S3maphorePlaylistSet[]
function PlaylistSets.takeUnused()
  local sets, bySet, unused = PlaylistSets.all(), PlaylistSets.playlists(), {}
  for index = 1, #sets do
    local set = sets[index]
    if
      not announced[set.id]
      and switches[set.id] == nil
      and not PlaylistSets.isOn(set.id)
      and PlaylistSets.countSongs(bySet[set.id]) > 0
    then
      announced[set.id] = true
      unused[#unused + 1] = set
    end
  end
  return unused
end

---@param values any
---@return table<string, boolean>
local function booleans(values)
  local result = {}
  if type(values) == 'table' then
    for key, value in next, values do
      if type(value) == 'boolean' then result[key] = value end
    end
  end
  return result
end

---@return S3maphorePlaylistSetsSave
function PlaylistSets.save()
  return { announced = booleans(announced), switches = booleans(switches) }
end

---@param data? S3maphorePlaylistSetsSave
---@return nil
function PlaylistSets.load(data)
  data = type(data) == 'table' and data or {}
  announced, switches, allowed = booleans(data.announced), booleans(data.switches), {}
end

return PlaylistSets
