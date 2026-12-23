---@module 'doc.s3maphoreTypes'
---@omw-context player

---One sentence on whether the open playlist plays at this moment, and if not, what it is waiting for.

local Catalog = require 'scripts.s3.music.playlistCatalog'
local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local MusicManager = require 'scripts.s3.music.musicManager'
local MusicSettings = require 'scripts.s3.music.musicSettings'
local Player = require 'scripts.s3.music.player'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local PlaylistSets = require 'scripts.s3.music.playlistSets'
local Text = require 'scripts.s3.music.text'

local MathHuge, TableConcat, next, pcall = math.huge, table.concat, next, pcall

---@type S3maphorePlayback
local Playback = {
  rules = require('scripts.s3.music.playlistRules').rules,
  state = require 'scripts.s3.music.playlistState',
}

local RightNow = {}

---@param id string
---@return string
local function nameOf(id) return MusicManager.playlistMetadata.getPlaylistDisplayName(id) end

---The rule that is not true at this moment, in the words the page has for it.
---@param id string
---@param root S3maphoreConditionNode
---@return string? sentence Nil when every rule is true.
local function missingRule(id, root)
  local source = Catalog.source(id)
  local ownCheck = source and source.playlist.isValidCallback

  ---@param node S3maphoreConditionNode
  ---@return boolean
  local function holds(node)
    local ok, matches = pcall(
      function() return PlaylistConditions.compile(node, Playback, nil, ownCheck)(Playback) end
    )
    return not ok or matches == true
  end

  local node = root
  if holds(node) then return end
  while node.kind == 'and' do
    local missing
    for index = 1, #node.children do
      if not holds(node.children[index]) then
        missing = node.children[index]
        break
      end
    end
    if not missing then return end
    node = missing
  end

  if node.kind ~= 'or' then return Text('NowRule', { rule = ConditionTree.summary(node) }) end
  local rules = {}
  for index = 1, #node.children do
    rules[index] = ConditionTree.sentence(node.children[index])
  end
  return Text('NowRules', { rules = TableConcat(rules, Text 'SentenceSeparator') })
end

---Whether a playlist borrows from another.
---@param playlist S3maphorePlaylist
---@param other S3maphorePlaylist?
---@return boolean
local function borrowsFrom(playlist, other)
  local lenders = playlist.fallback and playlist.fallback.playlists or {}
  for index = 1, #lenders do
    if other and lenders[index] == other.id then return true end
  end
  return false
end

---@param session S3maphorePlaylistEditorSession
---@param plays boolean Whether it can play at all.
---@return string?
function RightNow.describe(session, plays)
  local id, saved = session.id, session.saved
  local track, playlistId = Player.current()
  if track and playlistId == id then
    return Text(Player.isListening() and 'NowListening' or 'NowPlaying')
  end

  -- What keeps it from ever playing has been said already.
  if not id or not plays then return end
  if not saved then return Text 'NowNotSaved' end
  if not MusicSettings.MusicEnabled then return Text 'NowMusicOff' end

  local playlist = MusicManager.registeredPlaylists[id]
  if
    not playlist
    or not playlist.active
    or next(playlist.tracks) == nil
    or not PlaylistSets.allows(id)
  then
    return session.dirty() and Text 'NowNotSaved' or nil
  end
  if playlist.priority == MathHuge then return end

  local category = Catalog.category(playlist.priority)
  local fighting = MusicManager.activePlaydeck == MusicManager.battlePlaylists
  if category == 'Battle' and not fighting then return Text 'NowNotFighting' end
  if category == 'Explore' and fighting then return Text 'NowFighting' end

  local rule = missingRule(id, PlaylistConditions.deserialize(saved.condition))
  if rule then return rule end

  local desired = MusicManager.desiredPlaylist
  if not desired then return end
  if desired ~= playlist then
    local tied = desired.priority == playlist.priority
    return Text(tied and 'NowTied' or 'NowBeaten', { playlist = nameOf(desired.id) })
  end

  local current = MusicManager.currentPlaylist
  if Player.isListening() then return Text 'NowAfterListening' end
  if Player.quietFor() > 0 then return Text 'NowQuiet' end
  if track and current and borrowsFrom(playlist, current) then
    return Text('NowBorrowing', { playlist = nameOf(current.id) })
  end
  return Text 'NowNext'
end

return RightNow
