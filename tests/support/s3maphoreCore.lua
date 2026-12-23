---@omw-context none

---S3maphore's whole player script outside the game, for the suites to drive.

local StrFormat = string.format

---@diagnostic disable-next-line: undefined-global
local Bit = bit32 or require 'bit'

local PlaylistCount = 10
local Tick = 0.016
-- What looking at the clock takes, in seconds. A frame has the time to load one playlist.
local ReadCost = 0.003

local function noop() end

local function makeSection(values)
  local section = {}
  function section:get(key) return values[key] end
  function section:set(key, value) values[key] = value end
  function section:asTable() return values end
  function section:setLifeTime() end
  function section:subscribe() end
  return section
end

---@class S3maphoreTestOptions
---@field playlists? table<string, string> The Lua of each playlist file, by path.
---@field settings? table<string, any>
---@field modules? table<string, any> Stand-ins that replace the usual ones.
---@field missing? table<string, true> Music that is not installed.
---@field prepare? fun(modules: table<string, any>) Changes the stand-ins before anything is loaded. One taken out is the real one.
---@field yaml? table<string, table> What each YAML file holds, by path.
---@field activators? { id: string, name: string, model: string? }[]
---@field music? string[] What is in the music folder.
---@field rules? boolean Whether the rules are the real ones, or there are none.
---@field plays? boolean Whether tracks play until game.endTrack, and events sent to the player arrive.

---Start S3maphore's player script.
---@param options? S3maphoreTestOptions
local function bootCore(options)
  options = options or {}
  for name in next, package.loaded do
    if name:find '^scripts%.' or name:find '^openmw' or name:find '^doc%.' then
      package.loaded[name] = nil
    end
  end

  local log, messages, globalEvents, localEvents = {}, {}, {}, {}

  local cell = {
    id = 'test cell',
    name = 'Test Cell',
    isExterior = false,
    hasWater = false,
    hasTag = function() return false end,
  }

  local stat = function() return { base = 1, current = 1, modified = 1 } end
  local player = { dead = false }
  local actor = {
    activeEffects = function()
      return { getEffect = function() return { magnitude = 0 } end }
    end,
    getSelectedSpell = noop,
    getStance = function() return 0 end,
    isDead = function() return player.dead end,
    isSwimming = function() return false end,
    stats = { dynamic = { health = stat }, level = stat },
  }

  local self = {
    id = 'player',
    object = 'player object',
    cell = cell,
    controls = {},
    type = {
      isDead = actor.isDead,
      quests = function() return {} end,
      stats = actor.stats,
    },
    position = { x = 0, y = 0, z = 0 },
    sendEvent = function(_, name, data)
      localEvents[#localEvents + 1] = { name = name, data = data }
    end,
  }

  local sources, files = options.playlists, {}
  if sources then
    for path in next, sources do
      files[#files + 1] = path
    end
    for path in next, options.yaml or {} do
      files[#files + 1] = path
    end
    table.sort(files)
  else
    for index = 1, PlaylistCount do
      files[index] = StrFormat('playlists/test%02d.lua', index)
    end
  end

  local settings = { MusicEnabled = true, DebugEnable = false, FadeOutDuration = 1 }
  for key, value in next, options.settings or {} do
    settings[key] = value
  end

  -- The clock and the music, which a test moves on by hand.
  local clock = { hour = 0, real = 1 }
  local music = { played = {} }
  local triggers, held = {}, { shift = false }
  local sections = { SettingsS3Music = settings }
  local modules = {
    ['openmw.ambient'] = {
      isMusicPlaying = function() return music.track ~= nil end,
      stopMusic = function() music.track = nil end,
      streamMusic = function(path)
        if path == '' then
          music.track = nil
          return
        end
        music.played[#music.played + 1] = path
        if options.plays then music.track = path end
      end,
    },
    ['openmw.async'] = { callback = function(_, callback) return callback end },
    ['openmw.core'] = {
      API_REVISION = 0,
      l10n = require('support.l10n').l10n,
      getGameTime = function() return clock.hour * 3600 end,
      getRealTime = function()
        clock.real = clock.real + (options.readCost or ReadCost)
        return clock.real
      end,
      magic = { EFFECT_TYPE = { Levitate = 'levitate' } },
      getSimulationTime = function() return clock.real end,
      quit = noop,
      sendGlobalEvent = function(name, data)
        globalEvents[#globalEvents + 1] = { name = name, data = data }
      end,
      sound = { isEnabled = function() return true end },
    },
    ['openmw.debug'] = {
      isAIEnabled = function() return true end,
      isCollisionEnabled = function() return true end,
    },
    ['openmw.input'] = {
      CONTROLLER_BUTTON = setmetatable({}, { __index = function(_, name) return name end }),
      KEY = { A = 97, F6 = 6, F7 = 7, F8 = 8 },
      getKeyName = function(code) return code == 97 and 'A' or StrFormat('F%d', code) end,
      isKeyPressed = function(code) return held[code] == true end,
      isShiftPressed = function() return held.shift end,
      registerTriggerHandler = function(key, handler) triggers[key] = handler end,
    },
    ['openmw.interfaces'] = {
      s3 = { lf = { health = stat(), magicka = stat(), fatigue = stat() } },
    },
    ['openmw.markup'] = {
      loadYaml = function(path) return options.yaml and options.yaml[path] end,
    },
    ['openmw.nearby'] = { actors = {} },
    ['openmw.self'] = self,
    ['openmw.storage'] = {
      LIFE_TIME = { GameSession = 1 },
      globalSection = function() return makeSection {} end,
      playerSection = function(name)
        sections[name] = sections[name] or {}
        return makeSection(sections[name])
      end,
    },
    ['openmw.types'] = {
      Activator = { records = options.activators or {} },
      Actor = actor,
      Book = { records = {} },
      Creature = { records = {} },
      NPC = { objectIsInstance = noop, records = {}, stats = actor.stats },
    },
    ['openmw.util'] = {
      bitAnd = Bit.band,
      bitXor = Bit.bxor,
      loadCode = function(code, env) return setfenv(assert(loadstring(code)), env) end,
    },
    ['openmw.vfs'] = {
      fileExists = function(path) return not (options.missing and options.missing[path]) end,
      open = function(path)
        local code = sources and sources[path]
          or StrFormat(
            [[return { {
            id = %q,
            priority = PlaylistPriority.Explore,
            tracks = { 'music/test.mp3' },
            isValidCallback = function() return true end,
          } }]],
            path
          )
        return {
          read = function() return code end,
          close = function() return true end,
        }
      end,
      pathsWithPrefix = function(prefix)
        local index, paths = 0, prefix == 'playlists/' and files or options.music or {}
        return function()
          repeat
            index = index + 1
          until not paths[index] or paths[index]:sub(1, #prefix) == prefix
          return paths[index]
        end
      end,
    },
    ['openmw.ui'] = {
      showMessage = function(message) messages[#messages + 1] = message end,
    },
    ['openmw_aux.util'] = {
      callEventHandlers = function(handlers, ...)
        for index = #handlers, 1, -1 do
          if handlers[index](...) == false then return end
        end
      end,
    },
    ['scripts.s3.music.banner'] = { layout = { props = {}, content = {} }, update = noop },
    ['scripts.s3.music.combatState'] = {
      actorIsInCombat = function() return false end,
      batchPoll = noop,
      resetPollCycle = noop,
    },
    ['scripts.s3.music.playlistEditor'] = {
      init = noop,
      isVisible = function() return false end,
      onControllerButton = noop,
      refresh = noop,
      toggle = noop,
      update = noop,
    },
    ['scripts.s3.music.playlistRules'] = {
      rules = {},
      clearCellCache = noop,
      clearGlobalCombatTargetCache = noop,
      clearJournalCache = noop,
    },
    ['scripts.s3.spellUtil'] = {},
  }
  if options.rules then modules['scripts.s3.music.playlistRules'] = nil end
  for name, module in next, options.modules or {} do
    modules[name] = module
  end
  if options.prepare then options.prepare(modules) end
  for name, module in next, modules do
    package.loaded[name] = module
  end

  local realPrint = print
  print = function(message) log[#log + 1] = message end
  local ok, script = pcall(require, 'scripts.s3.music.core')
  print = realPrint
  assert(ok, script)

  local game = {
    clock = clock,
    globalEvents = globalEvents,
    held = held,
    sections = sections,
    player = player,
    triggers = triggers,
    log = log,
    messages = messages,
    music = music,
    script = script,
    settings = settings,
  }

  ---Hand over what the script sent to its own player, as the engine does before the next frame.
  local function deliver()
    if not options.plays then return end
    local pending = localEvents
    localEvents = {}
    for index = 1, #pending do
      local handler = script.eventHandlers[pending[index].name]
      if handler then handler(pending[index].data) end
    end
  end

  function game.tick(count, dt)
    print = function(message) log[#log + 1] = message end
    local tickOk, err = pcall(function()
      for _ = 1, count do
        deliver()
        clock.real = clock.real + (dt or Tick)
        script.engineHandlers.onUpdate(dt or Tick)
      end
    end)
    print = realPrint
    assert(tickOk, err)
  end

  ---Load everything and start the first track.
  function game.start()
    for _ = 1, 1000 do
      if game.initialization() then break end
      game.tick(1)
    end
    game.answerPresence()
    game.tick(10)
  end

  ---The track runs out, and the next one starts.
  function game.endTrack()
    music.track = nil
    game.tick(10)
  end

  function game.logged(text)
    local count = 0
    for index = 1, #log do
      if log[index]:find(text, 1, true) then count = count + 1 end
    end
    return count
  end

  function game.sent(events, name)
    local found
    for index = 1, #events do
      if events[index].name == name then found = events[index] end
    end
    return found
  end

  function game.initialization() return game.sent(globalEvents, 'S3maphoreInitializationComplete') end

  function game.trackChange() return game.sent(localEvents, 'S3maphoreTrackChanged') end

  function game.answerPresence()
    script.eventHandlers.S3maphoreCellPresenceUpdated {
      cellId = cell.id,
      generation = game.initialization().data[3],
    }
  end

  return game
end

return { boot = bootCore, playlistCount = PlaylistCount }
