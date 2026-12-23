---@module 'doc.s3maphoreTypes'
---@omw-context player

local Borrowing = require 'scripts.s3.music.borrowing'
local MusicManager = require 'scripts.s3.music.musicManager'
local MusicSettings = require 'scripts.s3.music.musicSettings'
local SilenceManager = require 'scripts.s3.music.silenceManager'
local musicUtil = require 'scripts.s3.music.util'
local randomGen = require 'scripts.s3.randomGen'

local error, next, Remove, StrFormat = error, next, table.remove, string.format

--- Maximum depth for recursive fallback resolution.
local MAX_FALLBACK_DEPTH = 10

--- Resolve a playlist ID through its fallback chain.
--- A fallback playlist that is missing, switched off or empty is passed over.
---@param newPlaylist S3maphorePlaylist
---@param depth integer? internal recursion depth counter
local function getPlaylistIdForTrackSelection(newPlaylist, depth)
  depth = (depth or 0) + 1

  if depth > MAX_FALLBACK_DEPTH then
    musicUtil.debugLog(
      'Fallback chain exceeded max depth (%d) for playlist "%s". Breaking to prevent infinite recursion.',
      MAX_FALLBACK_DEPTH,
      newPlaylist.id
    )
    return (Borrowing.firstWithSongs(newPlaylist) or newPlaylist).id
  end

  local fallbackData = newPlaylist.fallback
  if not fallbackData or not fallbackData.playlists then return newPlaylist.id end

  local useOtherPlaylist = randomGen.float() <= (fallbackData.playlistChance or 0.5)
  if not useOtherPlaylist then return newPlaylist.id end

  local numBackupPlaylists = #fallbackData.playlists
  if numBackupPlaylists == 0 then return newPlaylist.id end

  local selectedPlaylistIndex = randomGen.range(numBackupPlaylists, true)
  local selectedPlaylistId = fallbackData.playlists[selectedPlaylistIndex]

  -- An edit can bring back a reference that was dropped at startup.
  if not Borrowing.lender(selectedPlaylistId) then
    if next(newPlaylist.tracks) ~= nil then return newPlaylist.id end

    -- Without songs of its own it is up to the others.
    for _ = 2, numBackupPlaylists do
      selectedPlaylistIndex = selectedPlaylistIndex % numBackupPlaylists + 1
      selectedPlaylistId = fallbackData.playlists[selectedPlaylistIndex]
      if Borrowing.lender(selectedPlaylistId) then break end
    end
  end

  local selectedPlaylist = MusicManager.registeredPlaylists[selectedPlaylistId]

  -- Recurse into nested fallback chains
  local fallback = selectedPlaylist.fallback
  if fallback and fallback.playlists then
    return getPlaylistIdForTrackSelection(selectedPlaylist, depth)
  end

  return selectedPlaylistId
end

---@param playlistId string name of a playlist stored in registeredPlaylists table
local function selectTrackFromPlaylist(playlistId)
  local playlist = MusicManager.registeredPlaylists[playlistId]

  if not playlist then error(StrFormat('Playlist %s has not been registered!', playlistId)) end

  local playlistOrder = MusicManager.playlistsTracksOrder[playlist.id]
  local nextTrackIndex = Remove(playlistOrder)

  if not nextTrackIndex then error 'Can not fetch track: nextTrackIndex is nil' end

  -- If there are no tracks left, fill playlist again.
  if not next(playlistOrder) then
    playlistOrder = musicUtil.initTracksOrder(playlist.tracks, playlist.randomize)

    if not playlist.cycleTracks then MusicManager.finishedPlaylists[playlist] = true end

    -- If next track for randomized playist will be the same as one we want to play, swap it with random track.
    local count = #playlistOrder
    if playlist.randomize and count > 1 and playlistOrder[count] == nextTrackIndex then
      local index = randomGen.range(1, count - 1, true)
      playlistOrder[count], playlistOrder[index] = playlistOrder[index], playlistOrder[count]
    end

    MusicManager.playlistsTracksOrder[playlist.id] = playlistOrder
  end

  musicUtil.setStoredTracksOrder(playlist.id, playlistOrder)

  local trackPath = playlist.tracks[nextTrackIndex]

  if not trackPath then
    error(
      StrFormat(
        'Can not fetch track with index %s from playlist \'%s\'.',
        nextTrackIndex,
        playlist.id
      )
    )
  end

  return trackPath
end

---@param newPlaylist S3maphorePlaylist
---@param playbackParams S3maphorePlaybackParamsTable
local function switchPlaylist(newPlaylist, playbackParams)
  -- The playlist that was chosen decides what may interrupt it, and currentPlaylist is the one that
  -- actually produced currentTrack.
  local resolvedPlaylistId = getPlaylistIdForTrackSelection(newPlaylist)
  local resolvedPlaylist = MusicManager.registeredPlaylists[resolvedPlaylistId]
  local nextTrack = selectTrackFromPlaylist(resolvedPlaylistId)

  -- playOneTrack is still governed by the original playlist's intent
  if newPlaylist.playOneTrack then MusicManager.finishedPlaylists[newPlaylist] = true end

  if MusicManager.currentPlaylist and resolvedPlaylist.id == MusicManager.currentPlaylist.id then
    SilenceManager:updateSilenceParams(resolvedPlaylist)
  end

  MusicManager.chosenPlaylist = newPlaylist
  MusicManager.currentPlaylist = resolvedPlaylist
  MusicManager.currentTrack = nextTrack
  playbackParams.fadeOut = resolvedPlaylist.fadeOut or MusicSettings.FadeOutDuration
end

---@param oldPlaylist S3maphorePlaylist?
---@param newPlaylist S3maphorePlaylist
---@return boolean canSwitchPlaylist
local function canSwitchPlaylist(oldPlaylist, newPlaylist)
  if newPlaylist.interruptMode == MusicManager.INTERRUPT.Override then
    return true
  elseif not oldPlaylist then
    return true
  elseif oldPlaylist.interruptMode == MusicManager.INTERRUPT.Override then
    return true
  elseif oldPlaylist.interruptMode == MusicManager.INTERRUPT.Never then
    return false
  elseif
    MusicSettings.ForceFinishTrack
    and oldPlaylist.interruptMode == newPlaylist.interruptMode
    and not (oldPlaylist.atMarker or newPlaylist.atMarker)
  then
    return false
  elseif oldPlaylist.interruptMode <= MusicManager.INTERRUPT.Other then
    return true
  end

  musicUtil.debugLog(
    'Playlist Interrupt Modes Fell Through!\nOld Playlist: %s Interrupt Mode: %s\nNew Playlist: %s InterruptMode: %s',
    oldPlaylist.id,
    oldPlaylist.interruptMode,
    newPlaylist.id,
    newPlaylist.interruptMode
  )

  return false
end

return {
  canSwitchPlaylist = canSwitchPlaylist,
  getPlaylistIdForTrackSelection = getPlaylistIdForTrackSelection,
  selectTrackFromPlaylist = selectTrackFromPlaylist,
  switchPlaylist = switchPlaylist,
}
