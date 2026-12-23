---@module 'doc.s3maphoreTypes'
---@omw-context player

local error, floor, pairs, next, print, Remove, StrFormat, TableConcat, TableSort, type =
  error, math.floor, pairs, next, print, table.remove, string.format, table.concat, table.sort, type

local ModInfo = require 'scripts.s3.music.modInfo'

print(StrFormat('[ S3MAPHORE ]: Starting version %s', ModInfo.version))

local ambient = require 'openmw.ambient'
local async = require 'openmw.async'
---@type openmw.core
local core = require 'openmw.core'
local input = require 'openmw.input'
local self = require 'openmw.self'
local storage = require 'openmw.storage'
local types = require 'openmw.types'
local ui = require 'openmw.ui'

local Interfaces = require 'openmw.interfaces'
local s3lf = require('openmw.interfaces').s3.lf

local Magic = require 'scripts.s3.spellUtil'
local StateMachine = require('scripts.s3.statemachine').new()
local clear = require 'scripts.s3.clear'
StateMachine:state('idle', {})

---@type CombatState
local CombatState = require 'scripts.s3.music.combatState'
local Keys = require 'scripts.s3.music.keys'
local LoadProblems = require 'scripts.s3.music.loadProblems'
local MusicManager = require 'scripts.s3.music.musicManager'
local MusicSettings = require 'scripts.s3.music.musicSettings'
local PlaylistLoading = require 'scripts.s3.music.playlistLoader'
local PlaylistModule = require 'scripts.s3.music.playlistRules'
local PlaylistPriority = require 'doc.playlistPriority'
local PlaylistState, updateCellMetadata, refreshObjectPresenceScope =
  require 'scripts.s3.music.playlistState'
local Player = require 'scripts.s3.music.player'
local PlaylistCatalog = require 'scripts.s3.music.playlistCatalog'
local PlaylistEditor = require 'scripts.s3.music.playlistEditor'
local PlaylistSets = require 'scripts.s3.music.playlistSets'
local SilenceManager = require 'scripts.s3.music.silenceManager'
local Text = require 'scripts.s3.music.text'
local TrackSelection = require 'scripts.s3.music.trackSelection'
local musicUtil = require 'scripts.s3.music.util'
local stalledFor = require 'scripts.s3.music.stallWatchdog'
---@type Rand
local randomGen = require 'scripts.s3.randomGen'

---@type function?
local PlaylistLoader = PlaylistLoading.loadPlaylists
local LoadProgress = PlaylistLoading.progress

---@type S3maphorePlaylistEnv
local PlaylistEnv

--- updateCellMetadata for me, but not for thee
---@diagnostic disable-next-line: invisible
updateCellMetadata, PlaylistState.updateCellMetadata = PlaylistState.updateCellMetadata, nil
---@diagnostic disable-next-line: invisible
refreshObjectPresenceScope, PlaylistState.refreshObjectPresenceScope =
  PlaylistState.refreshObjectPresenceScope, nil

---@type PlaylistRules
local PlaylistRules = PlaylistModule.rules
local clearJournalCache = PlaylistModule.clearJournalCache
local clearGlobalCombatTargetCache = PlaylistModule.clearGlobalCombatTargetCache
local clearCellCache = PlaylistModule.clearCellCache

local musicSettingsSection = storage.playerSection 'SettingsS3Music'

local CollisionEnabled, IsDead, IsSoundEnabled, IsMusicPlaying, IsSwimming, SendEvent, SendGlobalEvent, StopMusic, StreamMusic, GetSelectedSpell, GetStance =
  require('openmw.debug').isCollisionEnabled,
  types.Actor.isDead,
  core.sound.isEnabled(),
  ambient.isMusicPlaying,
  types.Actor.isSwimming,
  self.sendEvent,
  core.sendGlobalEvent,
  ambient.stopMusic,
  ambient.streamMusic,
  types.Actor.getSelectedSpell,
  types.Actor.getStance

local ActiveEffects, LevitateEffect =
  types.Actor.activeEffects(self), core.magic.EFFECT_TYPE.Levitate
local GetMagicEffect = ActiveEffects.getEffect

local lastSelectedSpell, lastStance = GetSelectedSpell(self), GetStance(self)
local lastSpellSchool = lastSelectedSpell and Magic:getSpellSchool(lastSelectedSpell)

local resolverDirty, didTransition, waitingOnPresence, wasExterior = false, false, true, false
local journalDirty = false
local presenceGeneration, playbackEpoch = 0, 0

---@type QueuedEvent
local queuedEvent = {
  backup = {},
  data = nil,
  name = '',
}

--- Always actually use the `backup` table as `data` may be overwritten with
--- non-table types. see `clearQueuedData`
queuedEvent.data = queuedEvent.backup

local PlaybackParams = {
  fadeOut = MusicSettings.FadeOutDuration,
}

---@type S3maphorePlaybackChangeEventData
local TrackChangeData = {
  fadeOut = MusicSettings.FadeOutDuration,
  cellId = '',
  playbackEpoch = 0,
  playlistId = '',
  reason = MusicManager.STATE.TrackChanged,
  trackName = '',
}

local function roundToHundredths(n) return floor(n * 100 + 0.5) / 100 end

local resolvePlaylist = function() end

local function clearQueuedData()
  if type(queuedEvent.data) ~= 'table' then queuedEvent.data = queuedEvent.backup end
  clear(queuedEvent.data)
  queuedEvent.name = ''
end

local function requestPresence(oldCellId)
  presenceGeneration = presenceGeneration + 1
  playbackEpoch = playbackEpoch + 1
  waitingOnPresence = true
  SendGlobalEvent('S3maphoreUpdatePresence', { self.object, oldCellId, presenceGeneration })
end

-- The engine still starts a song that waits for another to fade out after the music was stopped. Only
-- asking for a song that is none takes it back.
local QuietParams = { fadeOut = 0.2 }

---@return nil
local function stopStream()
  StreamMusic('', QuietParams)
  StopMusic()
end

---Have a song of a playlist start, unless something changes before it does.
---@param playlist S3maphorePlaylist
---@return nil
local function announceTrack(playlist)
  clear(TrackChangeData)

  TrackChangeData.fadeOut = PlaybackParams.fadeOut
  TrackChangeData.cellId = self.cell.id
  TrackChangeData.playbackEpoch = playbackEpoch
  TrackChangeData.playlistId = playlist.id
  TrackChangeData.trackName = MusicManager.currentTrack
  TrackChangeData.reason = MusicManager.STATE.TrackChanged

  SendEvent(self, 'S3maphoreTrackChanged', TrackChangeData)
end

Player.connect {
  -- What was about to start does not, and silence is over.
  interrupt = function()
    playbackEpoch = playbackEpoch + 1
    SilenceManager.time = 0
    MusicManager.forceSkip = false
    clearQueuedData()
    StateMachine:transition 'update_playlist_state'
  end,
  resume = function()
    MusicManager.forceSkip, resolverDirty = true, true
    StreamMusic('', QuietParams)
  end,
  replay = function(song)
    local playlist = MusicManager.registeredPlaylists[song.playlistId]
    playbackEpoch = playbackEpoch + 1
    SilenceManager.time = 0
    MusicManager.forceSkip = false
    MusicManager.currentPlaylist, MusicManager.currentTrack = playlist, song.trackName
    PlaybackParams.fadeOut = playlist.fadeOut or MusicSettings.FadeOutDuration
    announceTrack(playlist)
    StateMachine:transition 'update_playlist_state'
  end,
  stream = function(track) StreamMusic(track, QuietParams) end,
}

StateMachine:state('update_playlist_state', function(dt)
  -- When sound is enabled, check silence before doing state work.
  -- When sound is disabled, skip the check entirely and proceed to state update.
  if IsSoundEnabled and SilenceManager:silenceActive() then return end

  --- Explicitly advance the generator on each round-robin cycle to improve distribution
  randomGen.int()

  if journalDirty then
    journalDirty = false
    resolvePlaylist()
  end

  if dt == 0 then return StateMachine:jump 'handle_playback' end

  local oldTod, newTod = PlaylistState.playlistTimeOfDay, MusicManager.playlistTimeOfDay()
  local TODChanged = oldTod and oldTod ~= newTod
  PlaylistState.playlistTimeOfDay = newTod

  local wasMoving, controls = PlaylistState.movementMode, self.controls
  if
    not CollisionEnabled()
    --- Magic effect enums are strings now
    --- This is why you use the enum values :)
    ---@diagnostic disable-next-line: param-type-mismatch
    or GetMagicEffect(ActiveEffects, LevitateEffect).magnitude > 0
  then
    PlaylistState.movementMode = 'flying'
  elseif IsSwimming(self) then
    PlaylistState.movementMode = 'swimming'
  elseif controls.sneak then
    PlaylistState.movementMode = 'sneaking'
  elseif controls.movement ~= 0 or controls.sideMovement ~= 0 then
    if controls.run then
      PlaylistState.movementMode = 'running'
    else
      PlaylistState.movementMode = 'walking'
    end
  else
    PlaylistState.movementMode = 'standing'
  end
  local movementChanged = wasMoving ~= PlaylistState.movementMode

  PlaylistState.normalizedHealth = roundToHundredths(s3lf.health.current / s3lf.health.base)
  PlaylistState.normalizedMagicka = roundToHundredths(s3lf.magicka.current / s3lf.magicka.base)
  PlaylistState.normalizedFatigue = roundToHundredths(s3lf.fatigue.current / s3lf.fatigue.base)

  local currentSpell = GetSelectedSpell(self)
  local currentSpellSchool = currentSpell and Magic:getSpellSchool(currentSpell)
  local spellSchoolChanged = lastSpellSchool ~= currentSpellSchool
  lastSpellSchool = currentSpellSchool
  PlaylistState.selectedSpellSchool = currentSpellSchool

  local currentStance = GetStance(self)
  local stanceChanged = lastStance ~= currentStance
  lastStance = currentStance

  if TODChanged or movementChanged or spellSchoolChanged or stanceChanged then
    queuedEvent.name = 'S3maphoreStateChanged'
    local flags = 0
    if TODChanged then flags = flags + MusicManager.STATE_FLAGS.TOD end
    if movementChanged then flags = flags + MusicManager.STATE_FLAGS.MOVEMENT end
    if spellSchoolChanged then flags = flags + MusicManager.STATE_FLAGS.SPELL_SCHOOL end
    if stanceChanged then flags = flags + MusicManager.STATE_FLAGS.STANCE end
    queuedEvent.data = flags
  end

  StateMachine:transition 'handle_playback'
end)

local function realResolvePlaylist()
  local newPlaylist = musicUtil.getActivePlaylistByPriority(
    MusicManager.specialPlaylists,
    PlaylistEnv.Playback,
    MusicManager.activePlaydeck,
    PlaylistSets.allows
  )

  if newPlaylist == MusicManager.desiredPlaylist then return end
  MusicManager.desiredPlaylist = newPlaylist
  resolverDirty = true
end

--- Validate all registered playlists' fallback references after loading completes.
--- Strips unregistered fallback playlist IDs and logs each removal so mod authors
--- can detect configuration errors immediately rather than at track-selection time.
local function validatePlaylistReferences()
  local dirty = false
  for playlistId, playlist in next, MusicManager.registeredPlaylists do
    local fallback = playlist.fallback
    if fallback and fallback.playlists then
      for i = #fallback.playlists, 1, -1 do
        local fallbackId = fallback.playlists[i]
        if not MusicManager.registeredPlaylists[fallbackId] then
          musicUtil.debugLog(
            'Removed unregistered fallback playlist "%s" from "%s"\'s fallback list.',
            fallbackId,
            playlistId
          )
          Remove(fallback.playlists, i)
          dirty = true
        end
      end
    end
  end
  if dirty then musicUtil.debugLog 'Fallback reference cleanup completed.' end
end

---A message that ends with what to press for more, or that there is nothing to press yet.
---@param message string
---@param values table<string, any>
---@return nil
local function announce(message, values)
  values.key = Keys.label(Keys.Open)
  ui.showMessage(Text(values.key and message or StrFormat('%sWithoutKey', message), values))
end

---Tell the player what loading the playlists turned up.
---@return nil
local function announceLoading()
  local problems = LoadProblems.all()
  if #problems > 0 then
    announce('AnnounceProblems', { count = #problems, file = problems[1].file })
  end

  local unused = PlaylistSets.takeUnused()
  if #unused == 0 then return end

  local titles = {}
  for index = 1, #unused do
    titles[index] = unused[index].title
  end
  announce('AnnounceUnusedSets', { sets = TableConcat(titles, Text 'ListSeparator') })
end

StateMachine:state('init_player', function()
  if not PlaylistLoader then error 'Playlist loader not found during initialization!' end

  PlaylistEnv = PlaylistLoader()

  if not PlaylistEnv then return end

  PlaylistLoader, resolvePlaylist = nil, realResolvePlaylist
  PlaylistEditor.init()
  TableSort(MusicManager.explorePlaylists, MusicManager.priorityThenRegistration)
  TableSort(MusicManager.battlePlaylists, MusicManager.priorityThenRegistration)
  TableSort(MusicManager.specialPlaylists, MusicManager.priorityThenRegistration)

  musicSettingsSection:subscribe(async:callback(function(_, key)
    if key == 'BannerEnabled' then
      MusicManager.updateBanner()
    elseif key == 'MusicEnabled' then
      musicUtil.debugLog('Music state changed to: %s', MusicSettings.MusicEnabled)

      MusicManager.forceSkip = false
      clearQueuedData()

      if MusicSettings.MusicEnabled then
        if not waitingOnPresence then
          MusicManager.desiredPlaylist, resolverDirty = nil, false
          resolvePlaylist()
          StateMachine:transition 'update_playlist_state'
        end
      else
        StateMachine:jump 'idle'

        Player.forget()
        if IsMusicPlaying() then
          stopStream()

          queuedEvent.data.reason = MusicManager.STATE.Disabled
          SendEvent(self, 'S3maphoreMusicStopped', queuedEvent.data)
        end

        MusicManager.currentPlaylist = nil
        MusicManager.currentTrack = nil
        MusicManager.desiredPlaylist, resolverDirty = nil, false
        playbackEpoch = playbackEpoch + 1
      end
    elseif
      key == 'PlayerTargetedCombatOnly'
      or key == 'CombatLevelGap'
      or key == 'CombatHealthThreshold'
    then
      CombatState.recomputeState()
      resolvePlaylist()
    elseif key == 'ScanAdjacentExteriorCells' then
      refreshObjectPresenceScope(musicSettingsSection:get(key) ~= false)
      clearCellCache()
      resolvePlaylist()
    end
  end))

  presenceGeneration = presenceGeneration + 1
  playbackEpoch = playbackEpoch + 1
  SendGlobalEvent('S3maphoreInitializationComplete', { self.object, nil, presenceGeneration })

  updateCellMetadata()

  validatePlaylistReferences()
  announceLoading()

  musicUtil.debugLog 'Coroutine load complete, initializing cell presence'
  StateMachine:transition 'idle'
end)

StateMachine:state('handle_playback', function()
  StateMachine:transition 'update_playlist_state'

  if queuedEvent.name ~= '' then
    SendEvent(self, queuedEvent.name, queuedEvent.data)
    clearQueuedData()
    return
  end

  if Player.isListening() then
    if not IsMusicPlaying() then Player.advance() end
    return
  end

  if waitingOnPresence then return end

  local musicPlaying = IsMusicPlaying()

  -- Resolver flagged a new playlist this tick
  if resolverDirty then
    resolverDirty = false

    if not MusicManager.desiredPlaylist then
      if musicPlaying then stopStream() end

      MusicManager.currentPlaylist = nil
      MusicManager.currentTrack = nil

      clearQueuedData()
      queuedEvent.data.reason = MusicManager.STATE.NoPlaylist
      SendEvent(self, 'S3maphoreMusicStopped', queuedEvent.data)
      return
    end

    if
      MusicManager.desiredPlaylist ~= MusicManager.currentPlaylist
      and TrackSelection.canSwitchPlaylist(
        MusicManager.currentPlaylist,
        MusicManager.desiredPlaylist
      )
    then
      MusicManager.forceSkip = true
    elseif MusicManager.desiredPlaylist ~= MusicManager.currentPlaylist and didTransition then
      local isExterior = PlaylistState.cellIsExterior
      local friendlyEnter = not PlaylistState.cellHasHostileActors
      local hostileEnter = PlaylistState.cellHasHostileActors

      local overworldCross = wasExterior
        and isExterior
        and MusicManager.desiredPlaylist.priority
          < (MusicManager.currentPlaylist and MusicManager.currentPlaylist.priority or 1000)

      if
        (MusicSettings.ForcePlaylistChangeOnFriendlyExteriorTransition and friendlyEnter)
        or (MusicSettings.ForcePlaylistChangeOnHostileExteriorTransition and hostileEnter)
        or (MusicSettings.ForcePlaylistChangeOnOverworldTransition and overworldCross)
      then
        MusicManager.forceSkip = true
      end
    end

    didTransition = false
  end

  -- Need a new track?
  local pickNewTrack = not musicPlaying or MusicManager.forceSkip

  if not pickNewTrack then return end

  -- A track can end on this state's turn, before the other has seen that silence is due.
  if IsSoundEnabled and not MusicManager.forceSkip and SilenceManager:silenceActive() then
    return
  end

  MusicManager.forceSkip = false

  local target = MusicManager.desiredPlaylist or MusicManager.currentPlaylist
  if not target then return end

  if MusicManager.finishedPlaylists[target] then
    MusicManager.finishedPlaylists[target] = nil
    target.active = false
    MusicManager.desiredPlaylist = nil
    MusicManager.currentPlaylist = nil
    MusicManager.currentTrack = nil
    return resolvePlaylist()
  end

  if target ~= MusicManager.currentPlaylist then
    TrackSelection.switchPlaylist(target, PlaybackParams)
  else
    SilenceManager:updateSilenceParams(target)
    MusicManager.currentTrack = TrackSelection.selectTrackFromPlaylist(target.id)
    PlaybackParams.fadeOut = target.fadeOut or MusicSettings.FadeOutDuration
  end

  announceTrack(target)
end)

MusicManager.addTrackChangedHandler(
  ---@param eventData S3maphorePlaybackChangeEventData
  function(eventData)
    musicUtil.debugLog(
      'Track changed! Current playlist is: %s Track: %s',
      eventData.playlistId,
      eventData.trackName
    )

    PlaybackParams.fadeOut = eventData.fadeOut or MusicSettings.FadeOutDuration
    StreamMusic(eventData.trackName, PlaybackParams)
    MusicManager.setNowPlaying(eventData)
    if eventData.reason == MusicManager.STATE.TrackChanged then Player.record(eventData) end
    MusicManager.updateBanner()
  end
)

StateMachine:start 'init_player'

---@param dt number
local function reportStalls(dt)
  local stage, progress
  if PlaylistLoader then
    stage, progress = 'playlists to load', LoadProgress.playlistCount
  elseif waitingOnPresence then
    stage, progress = 'cell presence', presenceGeneration
  end

  local stalledSeconds = stalledFor(dt, stage, progress)
  if not stalledSeconds then return end

  print(
    StrFormat(
      '[ S3MAPHORE ]: No music can play! Waited %d seconds for %s. State: %s. Playlists loaded: %d. Last playlist file: %s.',
      stalledSeconds,
      stage,
      StateMachine:current(),
      LoadProgress.playlistCount,
      LoadProgress.currentFile
    )
  )
  ui.showMessage(Text('AnnounceStalled', { seconds = stalledSeconds }))
end

Keys.on(Keys.Open, function()
  if PlaylistEditor.isVisible() and Keys.isTyping(Keys.Open) then return end
  PlaylistEditor.toggle()
end)

Keys.on(Keys.Previous, function()
  if PlaylistEditor.isVisible() and Keys.isTyping(Keys.Previous) then return end
  Player.previous()
end)

Keys.on(Keys.Skip, function()
  if PlaylistEditor.isVisible() and Keys.isTyping(Keys.Skip) then return end

  if input.isShiftPressed() then
    MusicManager.overrideMusicEnabled()
  else
    SendEvent(self, 'S3maphoreSkipTrack')
  end
end)

local scriptInterface = {
  interfaceName = 'S3maphore',

  ---@type openmw.interfaces.S3maphore
  interface = {
    actorIsInCombat = CombatState.actorIsInCombat,
    getCombatTargets = CombatState.getCombatTargets,
    isInCombat = CombatState.isInCombat,

    --- Constants
    const = setmetatable({
      STATE = MusicManager.STATE,
      TIME_MAP = MusicManager.TIME_MAP,
      INTERRUPT = MusicManager.INTERRUPT,
      STATE_FLAGS = MusicManager.STATE_FLAGS,
    }, {
      __newindex = function(_, k)
        error(StrFormat('I.S3maphore.const is read-only (attempted to set %s)', k), 2)
      end,
    }),

    --- Playback control
    getEnabled = MusicManager.getEnabled,
    overrideMusicEnabled = MusicManager.overrideMusicEnabled,
    playSpecialTrack = MusicManager.playSpecialTrack,
    setPlaylistActive = MusicManager.setPlaylistActive,
    skipTrack = MusicManager.skipTrack,

    --- Introspection
    getCurrentPlaylist = MusicManager.getCurrentPlaylist,
    getCurrentTrack = MusicManager.getCurrentTrack,
    getCurrentTrackInfo = MusicManager.getCurrentTrackInfo,
    getRegisteredPlaylists = MusicManager.getRegisteredPlaylists,
    getState = MusicManager.getState,
    listPlaylistFiles = MusicManager.listPlaylistFiles,
    listPlaylistsByPriority = MusicManager.listPlaylistsByPriority,
    silenceTime = MusicManager.silenceTime,

    --- Registration and hooks
    addTrackChangedHandler = MusicManager.addTrackChangedHandler,
    registerPlaylist = function(playlist)
      PlaylistCatalog.registerTransient(playlist)

      if PlaylistLoader then return end

      if playlist.priority <= PlaylistPriority.Special then
        TableSort(MusicManager.specialPlaylists, MusicManager.priorityThenRegistration)
      elseif playlist.priority <= PlaylistPriority.BattleVanilla then
        TableSort(MusicManager.battlePlaylists, MusicManager.priorityThenRegistration)
      else
        TableSort(MusicManager.explorePlaylists, MusicManager.priorityThenRegistration)
      end
    end,

    --- Death track
    getDeathTrack = MusicManager.getDeathTrack,
    resetDeathTrack = MusicManager.resetDeathTrack,
    setDeathTrack = MusicManager.setDeathTrack,

    --- Metadata, state, and direct queries
    playlistMetadata = MusicManager.playlistMetadata,
    playlistTimeOfDay = MusicManager.playlistTimeOfDay,
    rules = PlaylistRules,
    --- Light proxy for state to keep interface callers from
    --- writing or wasting allocations copying read-only versions
    state = setmetatable({}, {
      __index = PlaylistState,
      __newindex = function(_, k)
        error(StrFormat('S3maphore state is read-only (attempted to set %s)', k), 2)
      end,

      __pairs = function() return next, PlaylistState end,
    }),
  },

  engineHandlers = {

    onQuestUpdate = function(_, _)
      clearJournalCache()
      journalDirty = true

      if PlaylistLoader or not MusicSettings.MusicEnabled then return end

      StateMachine:transition 'update_playlist_state'
    end,

    onUpdate = function(dt)
      reportStalls(dt)
      CombatState.batchPoll(dt)
      StateMachine:tick(dt)
      PlaylistEditor.update()
    end,

    onControllerButtonPress = PlaylistEditor.onControllerButton,

    onSave = function()
      return {
        metadata = MusicManager.playlistMetadata.save(),
        playlistEditor = PlaylistCatalog.save(),
        playlistSets = PlaylistSets.save(),
        deathTrack = MusicManager.getDeathTrack(),
      }
    end,

    onLoad = function(data)
      if not data then return end

      MusicManager.playlistMetadata.load(data.metadata)
      PlaylistCatalog.load(data.playlistEditor)
      PlaylistSets.load(data.playlistSets)

      if data.deathTrack then MusicManager.setDeathTrack(data.deathTrack) end
    end,
  },
  eventHandlers = {
    S3maphoreCatalogChanged = function()
      if PlaylistLoader or waitingOnPresence then return end
      playbackEpoch = playbackEpoch + 1
      resolvePlaylist()
      PlaylistEditor.refresh()

      local current = MusicManager.currentPlaylist
      if
        MusicSettings.MusicEnabled
        and not Player.isListening()
        and current
        and not PlaylistSets.allows(current.id)
      then
        MusicManager.skipTrack()
      end
    end,
    Died = function()
      SendEvent(
        self,
        'S3maphoreSpecialTrack',
        { trackPath = MusicManager.getDeathTrack(), reason = MusicManager.STATE.Died }
      )

      if not PlaylistLoader then StateMachine:jump 'idle' end
    end,

    ---@param eventData CombatTargetChangedData
    OMWMusicCombatTargetsChanged = function(eventData)
      if IsDead(self) then return end

      CombatState.onTargetsChanged(eventData.actor, eventData.targets)

      if waitingOnPresence or PlaylistState.cellId ~= self.cell.id then return end

      musicUtil.debugLog('Updating playlist due to combat target change: %s', eventData.actor)
      resolvePlaylist()
    end,

    S3LFCellChanged = function(oldCellId)
      CombatState.resetPollCycle()
      didTransition, wasExterior = true, PlaylistState.cellIsExterior

      updateCellMetadata()

      if PlaylistLoader then return end
      Player.stop()

      musicUtil.debugLog 'Requesting CellPresence update from PLAYER scope'
      requestPresence(oldCellId)
    end,

    S3maphoreToggleMusic = function(enabled)
      MusicManager.overrideMusicEnabled(enabled)
      if not waitingOnPresence and MusicSettings.MusicEnabled then resolvePlaylist() end
    end,

    S3maphoreSkipTrack = function()
      if PlaylistLoader or not MusicSettings.MusicEnabled or Player.next() then return end

      StateMachine:transition 'update_playlist_state'
      MusicManager.skipTrack()
      if not waitingOnPresence then resolvePlaylist() end
    end,

    S3maphoreSpecialTrack = function(eventData)
      MusicManager.playSpecialTrack(eventData.trackPath, eventData.reason)
    end,

    S3maphoreSetDeathTrack = MusicManager.setDeathTrack,

    S3maphoreResetDeathTrack = MusicManager.resetDeathTrack,

    S3maphoreSetPlaylistActive = function(eventData)
      if PlaylistLoader then error 'S3maphoreSetPlaylistActive called during initialization!' end

      musicUtil.debugLog('Setting playlist %s to %s', eventData.playlist, eventData.state)

      MusicManager.setPlaylistActive(eventData.playlist, eventData.state)
      if waitingOnPresence or PlaylistState.cellId ~= self.cell.id then return end
      resolvePlaylist()
    end,

    ---@param eventData S3maphorePlaybackChangeEventData
    S3maphoreMusicStopped = function(eventData)
      musicUtil.debugLog('Music stopped: %s', eventData.reason)

      MusicManager.updateBanner()
    end,

    S3maphoreCellPresenceUpdated = function(presence)
      if presence.cellId ~= self.cell.id or presence.generation ~= presenceGeneration then
        return
      end

      waitingOnPresence = false
      clearCellCache()
      musicUtil.debugLog 'Resolving playlist after cell presence update!'
      resolvePlaylist()
      if MusicSettings.MusicEnabled then StateMachine:transition 'update_playlist_state' end
    end,

    S3maphoreWeatherChanged = function(weatherName)
      if PlaylistLoader then error 'S3maphoreWeatherChanged called during initialization!' end

      PlaylistState.weather = weatherName

      musicUtil.debugLog('Weather changed to %s', weatherName)

      if waitingOnPresence or PlaylistState.cellId ~= self.cell.id then return end

      resolvePlaylist()
      if MusicSettings.MusicEnabled then StateMachine:transition 'update_playlist_state' end
    end,

    ---@param hitObject openmw.LObject
    S3maphoreClearTargetCache = function(hitObject)
      if PlaylistLoader or not CombatState.actorIsInCombat(hitObject.id) then return end

      musicUtil.debugLog(
        'Clearing target cache for hit event on %s: %s',
        hitObject.recordId,
        hitObject.id
      )

      CombatState.onHit()
      clearGlobalCombatTargetCache()
      resolvePlaylist()
    end,

    ---@param flags S3maphoreStateChangedFlag
    S3maphoreStateChanged = function(flags)
      if waitingOnPresence or PlaylistState.cellId ~= self.cell.id then return end
      musicUtil.debugLog('Performing playlist resolution after state change! Flags: %s', flags)
      resolvePlaylist()
      if MusicSettings.MusicEnabled then StateMachine:transition 'update_playlist_state' end
    end,

    S3maphoreTrackChanged = function(eventData)
      if not MusicSettings.MusicEnabled then return end

      if
        eventData.reason == MusicManager.STATE.TrackChanged
        and (
          waitingOnPresence
          or eventData.cellId ~= self.cell.id
          or eventData.playbackEpoch ~= playbackEpoch
        )
      then
        return
      end

      Player.forget()
      MusicManager.callTrackChangedHandlers(eventData)
    end,

    ---@param eventData { oldMode: string, newMode: string, arg: any }
    UiModeChanged = function(eventData)
      if eventData.oldMode == Interfaces.UI.MODE.Interface then
        PlaylistEditor.onInterfaceLeft(eventData.newMode)
      end
    end,
  },
}

if core.API_REVISION >= 137 then
  scriptInterface.engineHandlers.onViewportResized = PlaylistEditor.onViewportResized
end

return scriptInterface
