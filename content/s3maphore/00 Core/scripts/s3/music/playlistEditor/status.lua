---@module 'doc.s3maphoreTypes'
---@omw-context player

---One sentence on whether the open playlist will play, and when.

local Catalog = require 'scripts.s3.music.playlistCatalog'
local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Text = require 'scripts.s3.music.text'
local vfs = require 'openmw.vfs'

local MathHuge = math.huge

local Status = {}

---@param tracks string[]
---@return integer
local function installed(tracks)
  local count = 0
  for index = 1, #tracks do
    if vfs.fileExists(tracks[index]) then count = count + 1 end
  end
  return count
end

---Whether a playlist borrows songs, so that it needs none of its own.
---@param properties table<string, any>
---@return boolean
local function borrows(properties)
  local fallback = properties.fallback
  return fallback ~= nil and (#(fallback.playlists or {}) > 0 or #(fallback.tracks or {}) > 0)
end

---@param session S3maphorePlaylistEditorSession
---@param set? S3maphorePlaylistSet The set that keeps it from playing, by being switched off.
---@return string text
---@return boolean plays
function Status.describe(session, set)
  local properties = session.working.properties
  if set then return Text('WontPlaySetOff', { set = set.title }), false end
  if properties.active == false then return Text 'WontPlayOff', false end

  local tracks = properties.tracks or {}
  local count = installed(tracks)
  if count == 0 and not borrows(properties) then
    -- One that comes from a file says which songs it wants, or finds them in a folder.
    local isBlank = #tracks == 0 and session.revertDeletes()
    return Text(isBlank and 'WontPlayNoSongs' or 'WontPlayNoMusic'), false
  end
  if properties.priority == MathHuge then
    return Text('PlaysWhenBorrowed', { count = count }), true
  end

  local condition = session.condition()
  local settled = ConditionTree.settled(condition)
  if settled == false then return Text 'WontPlayNever', false end
  if settled then return Text('PlaysEverywhere', { count = count }), true end
  return Text('PlaysWhen', { count = count, rules = ConditionTree.sentence(condition) }), true
end

---Whether saving would make a playlist play everywhere, which it did not do before.
---@param session S3maphorePlaylistEditorSession
---@return boolean
function Status.newlyEverywhere(session)
  local priority = session.working.properties.priority
  if priority == MathHuge or Catalog.category(priority) == 'Special' then return false end
  if ConditionTree.settled(session.condition()) ~= true then return false end

  local saved = session.saved
  return not saved or ConditionTree.settled(PlaylistConditions.deserialize(saved.condition)) ~= true
end

return Status
