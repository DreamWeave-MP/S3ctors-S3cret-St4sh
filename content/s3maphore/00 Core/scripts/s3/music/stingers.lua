---@module 'doc.s3maphoreTypes'
---@omw-context player

---Short pieces of music that something sets off. Each is a playlist with a `trigger`, picked like any
---other, by priority and condition, but only at the moment its trigger is set off.

local Interfaces = require 'openmw.interfaces'
local ambient = require 'openmw.ambient'
local core = require 'openmw.core'
local gameSelf = require 'openmw.self'

local MusicManager = require 'scripts.s3.music.musicManager'
local MusicSettings = require 'scripts.s3.music.musicSettings'
local Player = require 'scripts.s3.music.player'
local PlaylistSets = require 'scripts.s3.music.playlistSets'
local PlaylistState = require 'scripts.s3.music.playlistState'
local StingerTriggers = require 'scripts.s3.music.stingerTriggers'
local musicUtil = require 'scripts.s3.music.util'
---@type Rand
local randomGen = require 'scripts.s3.randomGen'

local StrFind, StrLower, StrMatch, error, next, pairs, type =
  string.find, string.lower, string.match, error, next, pairs, type

local MyType = gameSelf.type
local GetRealTime, IsDead, IsMusicPlaying = core.getRealTime, MyType.isDead, ambient.isMusicPlaying

-- Seconds between any two stingers, and between two looks at what has no event of its own.
local GlobalCooldown, PollInterval = 4, 0.5

-- Pausing or slowing the game leaves the music alone, and what plays over it.
local OverlayParams = { scale = false }

---@type S3maphorePlayback
local Playback = {
  rules = require('scripts.s3.music.playlistRules').rules,
  state = PlaylistState,
}

local Deck = MusicManager.stingerPlaylists

local Stingers = {}

---@type S3maphoreStingerControls
local controls

-- Whether the player is in the game, and what is already the case has been taken note of.
local ready = false

-- The names of the places that were entered before, in lower case, and whether a save had them.
---@type table<string, true>
local places = {}
local wasSaved = false

-- What the journal has: quests by their name, which several IDs can share, and the IDs that are done.
---@type table<string, true>, table<string, true>
local startedQuests, finishedIds = {}, {}

local fought, sincePoll = false, 0

---@type table<string, number>
local quietUntil = {}
local allQuietUntil = 0

-- The song each playlist had last, by its place.
---@type table<string, integer>
local lastSong = {}

-- The stinger that plays instead of the music, and whether the player was fighting when it began.
---@type string?
local replacing
local replacedBattle = false

---@param given S3maphoreStingerControls
---@return nil
function Stingers.connect(given) controls = given end

---@param trigger string
---@return boolean
local function hasTrigger(trigger)
  for index = 1, #Deck do
    if Deck[index].trigger == trigger then return true end
  end
  return false
end

---The first stinger of a trigger that can play now.
---@param trigger string
---@return S3maphorePlaylist?
local function pick(trigger)
  for index = 1, #Deck do
    local playlist = Deck[index]
    if
      playlist.trigger == trigger
      and playlist.active
      and next(playlist.tracks) ~= nil
      and PlaylistSets.allows(playlist.id)
      -- What the player chose to hear is not cut short.
      and (playlist.stinger.mode == 'overlay' or not Player.isListening())
      and playlist.isValidCallback(Playback)
    then
      return playlist
    end
  end
end

---@param playlist S3maphorePlaylist
---@return string
local function nextSong(playlist)
  local count, last = #playlist.tracks, lastSong[playlist.id]
  local index = (last or 0) % count + 1
  if playlist.randomize and count > 1 then
    if last and last <= count then
      index = randomGen.range(1, count - 1, true)
      if index >= last then index = index + 1 end
    else
      index = randomGen.range(1, count, true)
    end
  end
  lastSong[playlist.id] = index
  return playlist.tracks[index]
end

---Set off a trigger.
---@param trigger string One of S3maphore's own, or any other that a playlist has.
---@return boolean played
function Stingers.play(trigger)
  if type(trigger) ~= 'string' then error('A stinger is set off by the name of its trigger', 2) end

  if
    not ready
    or not MusicSettings.MusicEnabled
    or MusicSettings.StingersEnabled == false
    or IsDead(gameSelf)
  then
    return false
  end

  trigger = StingerTriggers.canonical(trigger)
  local now = GetRealTime()
  if now < allQuietUntil or now < (quietUntil[trigger] or 0) then return false end

  local playlist = pick(trigger)
  if not playlist then return false end

  local track, options = nextSong(playlist), playlist.stinger
  ---@cast options -nil
  allQuietUntil = now + GlobalCooldown
  quietUntil[trigger] = now + (options.cooldown or StingerTriggers.DefaultCooldown)
  musicUtil.debugLog('Playing stinger of %s from %s: %s', trigger, playlist.id, track)

  if options.mode == 'replace' then
    replacing, replacedBattle = track, PlaylistState.isInCombat
    controls.replace {
      fadeOut = playlist.fadeOut or MusicSettings.FadeOutDuration,
      playlistId = playlist.id,
      reason = MusicManager.STATE.SpecialTrackPlaying,
      trackName = track,
    }
  else
    ambient.playSoundFile(track, OverlayParams)
  end
  return true
end

---Whether a stinger plays instead of the music, which then waits. Only a fight does not.
---@return boolean
function Stingers.isReplacing()
  if not replacing then return false end
  if
    IsMusicPlaying()
    and MusicManager.getNowPlaying().trackName == replacing
    and (replacedBattle or not PlaylistState.isInCombat)
  then
    return true
  end
  replacing = nil
  return false
end

---The place a cell belongs to: what its name has before the first comma, so that a town and its houses
---are one.
---@param cellName string
---@return string?
local function placeOf(cellName)
  local name = StrLower(cellName)
  local place = StrMatch(name, '^%s*([^,]-)%s*,') or StrMatch(name, '^%s*(.-)%s*$')
  return place ~= '' and place or nil
end

---@param questId string
---@return string?
local function questName(questId)
  local record = core.dialogue.journal.records[questId]
  local name = record and record.questName
  return name and name ~= '' and StrLower(name) or nil
end

-- What has to be looked at for a change, because nothing says when it does. Each is a number that
-- goes up.
---@type { trigger: S3maphoreStingerTrigger, read: (fun(): number) }[]
local Watched = {
  { trigger = 'levelUp', read = function() return MyType.stats.level(gameSelf).current end },
  { trigger = 'bounty', read = function() return MyType.getCrimeLevel(gameSelf) end },
  {
    trigger = 'promotion',
    read = function()
      local factions, ranks = MyType.getFactions(gameSelf), 0
      for index = 1, #factions do
        ranks = ranks + MyType.getFactionRank(gameSelf, factions[index])
      end
      return ranks
    end,
  },
}

---@type table<S3maphoreStingerTrigger, number>
local lastSeen = {}

---@param dt number
---@return nil
function Stingers.update(dt)
  if not ready or dt == 0 then return end
  sincePoll = sincePoll + dt
  if sincePoll < PollInterval then return end
  sincePoll = 0

  for index = 1, #Watched do
    local watched = Watched[index]
    local trigger = watched.trigger
    -- What no stinger is for is not looked at, and starts anew once there is one.
    local value = hasTrigger(trigger) and watched.read() or nil
    local before = lastSeen[trigger]
    lastSeen[trigger] = value
    if value and before and value > before then Stingers.play(trigger) end
  end
end

---Places the player has been to are no discovery.
---@param cellNames string[]
---@return nil
function Stingers.remember(cellNames)
  for index = 1, #cellNames do
    local place = placeOf(cellNames[index])
    if place then places[place] = true end
  end
end

---Take note of what is already the case, which is nothing new to the player.
---@return nil
local function begin()
  if not wasSaved then
    -- A game from before there were stingers. What the cells outdoors are called has to be asked.
    local outdoors = {}
    for cellId in next, Interfaces.s3.lf.cellsVisited or {} do
      if StrFind(cellId, '^Esm3ExteriorCell') then
        outdoors[#outdoors + 1] = cellId
      else
        Stingers.remember { cellId }
      end
    end
    if #outdoors > 0 then
      core.sendGlobalEvent('S3maphoreCellsVisited', { gameSelf.object, outdoors })
    end
  end

  for _, quest in pairs(MyType.quests(gameSelf)) do
    local name = questName(quest.id)
    if name then startedQuests[name] = true end
    if quest.finished then finishedIds[quest.id] = true end
  end
end

---The player is somewhere, and what is there is known.
---@return nil
function Stingers.arrive()
  local isStart = not ready
  if isStart then begin() end

  local place = placeOf(gameSelf.cell.name)
  local isNew = false
  if place and not places[place] then
    places[place], isNew = true, true
  end

  ready = true
  if isNew and not isStart then Stingers.play 'discovery' end
end

---Whether the journal already has a quest as completed, by another ID of the same name.
---@param name string
---@param questId string
---@return boolean
local function isFinishedElsewhere(name, questId)
  for _, quest in pairs(MyType.quests(gameSelf)) do
    if quest.id ~= questId and quest.finished and questName(quest.id) == name then return true end
  end
  return false
end

---@param questId string
---@return nil
function Stingers.onQuestUpdate(questId)
  if not ready then return end
  local name, quest = questName(questId), MyType.quests(gameSelf)[questId]
  -- One without a name is not in the journal: the game only counts with it.
  if not name or not quest then return end

  local wasStarted, wasFinished = startedQuests[name], finishedIds[questId]
  startedQuests[name], finishedIds[questId] = true, quest.finished or nil
  if quest.finished and not wasFinished and not isFinishedElsewhere(name, questId) then
    Stingers.play 'questCompleted'
  elseif not wasStarted then
    Stingers.play 'questStarted'
  end
end

---Someone's targets changed. The fight is won when the last enemy that counts for the music has died,
---and not when it got away.
---@param eventData CombatTargetChangedData
---@return nil
function Stingers.onCombatTargets(eventData)
  if PlaylistState.isInCombat then
    fought = true
    return
  end
  if not fought or eventData.targets[1] ~= nil then return end

  fought = false
  local actor = eventData.actor
  if actor and actor:isValid() and actor.type.isDead(actor) then Stingers.play 'combatWon' end
end

---@return S3maphoreStingersSave
function Stingers.save()
  -- Saved before the player was anywhere, there is only what the last save said of any place.
  return { places = (ready or wasSaved) and places or nil }
end

---@param data? S3maphoreStingersSave
---@return nil
function Stingers.load(data)
  if type(data) ~= 'table' or type(data.places) ~= 'table' then return end
  places, wasSaved = {}, true
  for place in next, data.places do
    places[place] = true
  end
end

return Stingers
