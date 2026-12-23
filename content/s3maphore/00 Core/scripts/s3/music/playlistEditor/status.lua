---@module 'doc.s3maphoreTypes'
---@omw-context player

---What keeps the open playlist from ever playing.

local Catalog = require 'scripts.s3.music.playlistCatalog'
local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Text = require 'scripts.s3.music.text'
local borrowsAlways = require 'scripts.s3.music.borrowsAlways'
local vfs = require 'openmw.vfs'

local MathHuge = math.huge

local Status = {}

---@param tracks string[]
---@return boolean
local function anyInstalled(tracks)
  for index = 1, #tracks do
    if vfs.fileExists(tracks[index]) then return true end
  end
  return false
end

---Whether a playlist borrows songs, so that it needs none of its own.
---@param properties table<string, any>
---@return boolean
local function borrows(properties)
  local fallback = properties.fallback
  return borrowsAlways(properties) or fallback ~= nil and #(fallback.tracks or {}) > 0
end

---@param session S3maphorePlaylistEditorSession
---@param set? S3maphorePlaylistSet The set that keeps it from playing, by being switched off.
---@return string? reason Nil for a playlist that can play.
function Status.whyNever(session, set)
  local properties = session.working.properties
  if set then return Text('WhySetOff', { set = set.title }) end
  if properties.active == false then return Text 'WhyOff' end

  local tracks = properties.tracks or {}
  if not properties.silent and not anyInstalled(tracks) and not borrows(properties) then
    -- One whose file asks for songs in a folder has none until they are installed.
    local source = Catalog.source(session.id)
    local isBlank = #tracks == 0 and not (source and #(source.playlist.tracks or {}) == 0)
    return Text(isBlank and 'WhyNoSongs' or 'WhyNoMusic')
  end
  if properties.priority == MathHuge then return end
  if ConditionTree.settled(session.condition()) == false then return Text 'WhyNever' end
end

---Whether saving would make a playlist play everywhere, which it did not do before.
---@param session S3maphorePlaylistEditorSession
---@return boolean
function Status.newlyEverywhere(session)
  local priority = session.working.properties.priority
  if session.working.properties.trigger then return false end
  if priority == MathHuge or Catalog.category(priority) == 'Special' then return false end
  if ConditionTree.settled(session.condition()) ~= true then return false end

  local saved = session.saved
  return not saved or ConditionTree.settled(PlaylistConditions.deserialize(saved.condition)) ~= true
end

return Status
