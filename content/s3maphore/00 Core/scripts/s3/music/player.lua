---@module 'doc.s3maphoreTypes'
---@omw-context player

---What a music player does with the music: go back to the last song, go on to the next, and listen to
---a song that would not play by itself. Listening is over when the player says so, and is never
---saved. The core does the playing, by the controls it hands over.

local MusicManager = require 'scripts.s3.music.musicManager'
local MusicSettings = require 'scripts.s3.music.musicSettings'
local SilenceManager = require 'scripts.s3.music.silenceManager'
local ambient = require 'openmw.ambient'
local vfs = require 'openmw.vfs'

local MathCeil, TableRemove = math.ceil, table.remove

local FileExists, IsMusicPlaying = vfs.fileExists, ambient.isMusicPlaying

local LongestHistory = 100

local Player = {}

---@type S3maphorePlayerControls
local controls

-- The songs that played by themselves, oldest first, and which of them is the one to go back from.
---@type S3maphorePlayedSong[]
local history = {}
local position = 0

---@type S3maphoreListening?
local listening

---@param given S3maphorePlayerControls
---@return nil
function Player.connect(given) controls = given end

---@return boolean
function Player.isListening() return listening ~= nil end

---@return S3maphoreListening?
function Player.listening() return listening end

---The next song of what is listened to that can be played.
---@param from integer
---@param step 1|-1
---@return integer?
local function playableFrom(from, step)
  if not listening then return end
  local tracks = listening.tracks
  while tracks[from] do
    if FileExists(tracks[from]) then return from end
    from = from + step
  end
end

---@param index integer
---@return nil
local function listenTo(index)
  if not listening then return end
  listening.index = index
  controls.stream(listening.tracks[index])
end

---Play songs one after the other, whatever would play by itself.
---@param tracks string[]
---@param index? integer The song to start with.
---@param playlistId? string The playlist they are from.
---@return boolean started
function Player.listen(tracks, index, playlistId)
  if not MusicSettings.MusicEnabled then return false end

  local copy = {}
  for trackIndex = 1, #tracks do
    copy[trackIndex] = tracks[trackIndex]
  end

  local before = listening
  listening = { index = 0, playlistId = playlistId, tracks = copy }
  local first = playableFrom(index or 1, 1)
  if not first then
    listening = before
    return false
  end

  if not before then controls.interrupt() end
  listenTo(first)
  return true
end

---Stop listening, and let the music that belongs here play again.
---@return nil
function Player.stop()
  if not listening then return end
  listening = nil
  controls.resume()
end

---Stop listening without playing anything else, because something else already does.
---@return nil
function Player.forget() listening = nil end

---The song that was listened to is over.
---@return nil
function Player.advance()
  local following = listening and playableFrom(listening.index + 1, 1)
  if following then
    listenTo(following)
  else
    Player.stop()
  end
end

---Keep a song that started by itself.
---@param song S3maphorePlaybackChangeEventData
---@return nil
function Player.record(song)
  local current = history[position]
  if current and current.trackName == song.trackName and current.playlistId == song.playlistId then
    return
  end

  for index = #history, position + 1, -1 do
    history[index] = nil
  end
  history[#history + 1] = { playlistId = song.playlistId, trackName = song.trackName }
  if #history > LongestHistory then TableRemove(history, 1) end
  position = #history
end

---@param index integer
---@param step 1|-1
---@return integer?
local function replayableFrom(index, step)
  while history[index] do
    local song = history[index]
    if MusicManager.registeredPlaylists[song.playlistId] and FileExists(song.trackName) then
      return index
    end
    index = index + step
  end
end

---Where Previous goes. When nothing plays, or something that is not in the history, that is the
---last song there was.
---@return integer?
local function previousSong()
  local current, song = history[position], MusicManager.getNowPlaying()
  local isCurrent = current and IsMusicPlaying() and current.trackName == song.trackName
  return replayableFrom(isCurrent and position - 1 or position, -1)
end

---@param index integer
---@return nil
local function replay(index)
  position = index
  controls.replay(history[index])
end

---Whether there is a song to go back to.
---@return boolean
function Player.hasPrevious()
  if not MusicSettings.MusicEnabled then return false end
  if listening then return playableFrom(listening.index - 1, -1) ~= nil end
  return not MusicManager.isSilent() and previousSong() ~= nil
end

---Whether there is anything to go on to, which there is not while a playlist keeps quiet.
---@return boolean
function Player.hasNext() return MusicSettings.MusicEnabled and Player.keptQuietBy() == nil end

---@return nil
function Player.previous()
  if not Player.hasPrevious() then return end
  if listening then
    listenTo(playableFrom(listening.index - 1, -1) --[[@as integer]])
  else
    replay(previousSong() --[[@as integer]])
  end
end

---Go on to the next song: of what is listened to, or the one that Previous came back from.
---@return boolean handled False when it is up to the playlists what comes next.
function Player.next()
  if listening then
    Player.advance()
    return true
  end
  if Player.keptQuietBy() then return true end

  local following = MusicSettings.MusicEnabled and replayableFrom(position + 1, 1)
  if not following then return false end
  replay(following)
  return true
end

---What plays, if anything does.
---@return string? trackName
---@return string? playlistId
function Player.current()
  if listening then return listening.tracks[listening.index], listening.playlistId end
  if not MusicSettings.MusicEnabled or not IsMusicPlaying() then return end
  local song = MusicManager.getNowPlaying()
  return song.trackName, song.playlistId
end

---The playlist that keeps the music quiet, if that is why nothing plays.
---@return string? playlistId
function Player.keptQuietBy()
  if not MusicSettings.MusicEnabled or not MusicManager.isSilent() or Player.current() then
    return
  end
  ---@type S3maphorePlaylist
  local playlist = MusicManager.currentPlaylist
  return playlist.id
end

---How long it stays quiet until the next song, in whole seconds.
---@return integer
function Player.quietFor()
  if listening or not MusicSettings.MusicEnabled or IsMusicPlaying() then return 0 end
  return MathCeil(SilenceManager.time)
end

return Player
