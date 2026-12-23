---@module 'doc.s3maphoreTypes'
---@omw-context player

---One sentence on whether the open playlist plays at this moment, and if not, what it is waiting for.

local Borrowing = require 'scripts.s3.music.borrowing'
local Catalog = require 'scripts.s3.music.playlistCatalog'
local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local MusicManager = require 'scripts.s3.music.musicManager'
local MusicPlaces = require 'scripts.s3.music.musicPlaces'
local MusicSettings = require 'scripts.s3.music.musicSettings'
local Player = require 'scripts.s3.music.player'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local PlaylistSets = require 'scripts.s3.music.playlistSets'
local StingerFields = require 'scripts.s3.music.playlistEditor.stingerFields'
local Text = require 'scripts.s3.music.text'

local MathCeil, MathHuge, TableConcat, pcall = math.ceil, math.huge, table.concat, pcall

---@type S3maphorePlayback
local Playback = {
  rules = require('scripts.s3.music.playlistRules').rules,
  state = require 'scripts.s3.music.playlistState',
}

local RightNow = {}

---@param id string
---@return string
local function nameOf(id) return MusicManager.playlistMetadata.getPlaylistDisplayName(id) end

---What is the case instead of the rule that is not true at this moment.
---@param id string
---@param root S3maphoreConditionNode
---@return string? reason Nil when every rule is true.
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

  if node.id == 'musicMarker' and #node.args[1] == 1 then
    local distance = MusicPlaces.edge(node.args[1][1])
    if distance and distance < 0 then
      return Text('WhyFarther', { distance = MathCeil(-distance) })
    end
  end
  if node.kind ~= 'or' then
    return Text('WhyRule', { rule = ConditionTree.whyNot(node, Playback.state.cellName) })
  end
  local rules = {}
  for index = 1, #node.children do
    rules[index] = ConditionTree.sentence(node.children[index])
  end
  return Text('WhyNoneOf', { rules = TableConcat(rules, Text 'SentenceSeparator') })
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
---@param never? string What keeps it from ever playing.
---@return 'Playing'|'Listening'|'Waiting'|'Idle'|'Never' state
---@return string? reason
function RightNow.describe(session, never)
  local id, saved = session.id, session.saved
  local track, playlistId = Player.current()
  if track and playlistId == id then return Player.isListening() and 'Listening' or 'Playing' end

  if never then return 'Never', never end
  if not id or not saved then return 'Idle', Text 'WhyNotSaved' end
  if not MusicSettings.MusicEnabled then return 'Idle', Text 'WhyMusicOff' end

  local playlist = MusicManager.registeredPlaylists[id]
  if not playlist or not playlist.active or not PlaylistSets.allows(id) then
    return 'Idle', session.dirty() and Text 'WhyNotSaved' or nil
  end
  if not Borrowing.canPlay(playlist) then
    return 'Idle', Text(session.dirty() and 'WhyNotSaved' or 'WhyNothingToBorrow')
  end
  if playlist.trigger then
    if MusicSettings.StingersEnabled == false then return 'Idle', Text 'WhyStingersOff' end
    return 'Idle',
      missingRule(id, PlaylistConditions.deserialize(saved.condition)) or Text(
        'WhyTrigger',
        { trigger = StingerFields.name(playlist.trigger) }
      )
  end
  if playlist.priority == MathHuge then return 'Idle', Text 'WhyBorrowedOnly' end

  local category = Catalog.category(playlist.priority)
  local fighting = MusicManager.activePlaydeck == MusicManager.battlePlaylists
  if category == 'Battle' and not fighting then return 'Idle', Text 'WhyNotFighting' end
  if category == 'Explore' and fighting then return 'Idle', Text 'WhyFighting' end

  local rule = missingRule(id, PlaylistConditions.deserialize(saved.condition))
  if rule then return 'Idle', rule end

  local desired = MusicManager.desiredPlaylist
  if not desired then return 'Idle' end
  if desired ~= playlist then
    local tied = desired.priority == playlist.priority
    return 'Idle', Text(tied and 'WhyTied' or 'WhyBeaten', { playlist = nameOf(desired.id) })
  end

  local current = MusicManager.currentPlaylist
  if Player.isListening() then return 'Waiting', Text 'WhyAfterListening' end
  if Player.keptQuietBy() == id then return 'Playing', Text 'WhySilent' end
  if Player.quietFor() > 0 then return 'Waiting', Text 'WhyQuiet' end
  if track and current and borrowsFrom(playlist, current) then
    return 'Playing', Text('WhyBorrowing', { playlist = nameOf(current.id) })
  end
  return 'Waiting', Text 'WhyNext'
end

---What could play at this moment, the most important first: each is there for when those before it are
---not.
---@param most integer
---@return string[] ids
function RightNow.stack(most)
  local ids = {}

  ---@param deck S3maphorePlaylist[]?
  ---@return nil
  local function add(deck)
    for index = 1, deck and #deck or 0 do
      if #ids == most then return end
      local playlist = deck[index]
      if playlist.active and Borrowing.canPlay(playlist) and PlaylistSets.allows(playlist.id) then
        local ok, matches = pcall(playlist.isValidCallback, Playback)
        if ok and matches then ids[#ids + 1] = playlist.id end
      end
    end
  end

  add(MusicManager.specialPlaylists)
  add(MusicManager.activePlaydeck)
  return ids
end

return RightNow
