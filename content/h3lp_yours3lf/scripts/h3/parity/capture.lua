---@omw-context player

local I = require 'openmw.interfaces'
local core = require 'openmw.core'
local input = require 'openmw.input'
local openmwDebug = require 'openmw.debug'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local manifest = require 'scripts.h3.parity.manifest'
local nearestOf = require 'scripts.h3.parity.target'
local reconstructions = require 'scripts.h3.parity.reconstructions'
local trace = require 'scripts.s3.fixtures.trace'

local CoroutineCreate, CoroutineResume, CoroutineStatus, CoroutineYield, MathCeil, StrFormat, TableConcat, ToString =
  coroutine.create,
  coroutine.resume,
  coroutine.status,
  coroutine.yield,
  math.ceil,
  string.format,
  table.concat,
  tostring

local ContentFiles, GetGmst, GetRealTime, IsMouseButtonPressed, IsWorldPaused, Vector2 =
  core.contentFiles,
  core.getGMST,
  core.getRealTime,
  input.isMouseButtonPressed,
  core.isWorldPaused,
  util.vector2

local Fixture, Context = 'h3ui_parity', 'player'
local Attempts, LeftButton = 2, 1
local DefaultSettleSeconds, DefaultShotSeconds = 0.5, 1
-- How long a window the fixture opens, or a pause it asks for, may take to show.
local OpenSeconds = 5
-- A wait lasts at least this many frames, however short: takeScreenshot captures a later frame,
-- and a change to the screen shows a frame after it is made.
local LeastFrames = 5
-- How long the status line stays away after a capture, so the captured frame never holds it.
local ClearSeconds = 0.25
local EmptyOptions = {}

-- The engine adds builtin.omwscripts before every configured file (apps/openmw/main.cpp).
local AllowedContent = {
  ['bloodmoon.esm'] = true,
  ['builtin.omwscripts'] = true,
  ['h3-parity-auto.omwscripts'] = true,
  ['h3-parity.omwscripts'] = true,
  ['h3lp yours3lf.esp'] = true,
  ['morrowind.esm'] = true,
  ['tribunal.esm'] = true,
}

local sequence = 0
local settleSeconds = DefaultSettleSeconds
local shotSeconds = DefaultShotSeconds
local hudWasVisible = true

---@type thread?
local runner
---@type openmw.ui.Element?
local reconstruction
---@type openmw.ui.Element?
local status
---@type string?
local statusText
-- The UI mode on top, as the engine last reported it.
---@type string?
local currentMode
-- The mode last set with a window list, while its other windows are still disabled.
---@type string?
local limitedMode
-- The line that says which layout is being captured, shown again once a step by hand is done.
---@type string?
local progressText
-- The character creation dialog that is on screen until it is closed by hand.
---@type H3UI.ParityManifestEntry?
local openDialog

---@param event string
---@param phase string
---@param fields? table<string, string|number|boolean>
---@return nil
local function emit(event, phase, fields)
  sequence = sequence + 1

  local line = fields or {}
  line.fixture = Fixture
  line.ctx = Context
  line.seq = sequence
  line.event = event
  line.phase = phase
  trace.emit(line)
end

---@param done fun(): boolean
---@param seconds? number Give up after this long; wait without end when absent.
---@return boolean reached
local function waitFor(done, seconds)
  local deadline = seconds and GetRealTime() + seconds
  while not done() do
    if deadline and GetRealTime() >= deadline then return false end
    CoroutineYield()
  end

  return true
end

---@param seconds number
---@return nil
local function waitSeconds(seconds)
  local deadline = GetRealTime() + seconds
  local frames = 0
  repeat
    CoroutineYield()
    frames = frames + 1
  until frames >= LeastFrames and GetRealTime() >= deadline
end

---@return boolean
local function noMode() return currentMode == nil end

---@return boolean
local function worldRuns() return not IsWorldPaused() end

---@return boolean
local function leftButtonUp() return not IsMouseButtonPressed(LeftButton) end

---@return boolean
local function leftButtonDown() return IsMouseButtonPressed(LeftButton) end

---@return nil
local function waitClick()
  waitFor(leftButtonUp)
  waitFor(leftButtonDown)
  waitFor(leftButtonUp)
end

---@return nil
local function hideStatus()
  if not status then return end

  status:destroy()
  status = nil
end

-- The run's one line of instructions. It lies over every window and stays until the step it asks
-- for is done; message boxes would not do, as they go with the HUD and after a few seconds.
---@return nil
local function drawStatus()
  hideStatus()
  if not statusText then return end

  local templates = I.MWUI.templates
  status = ui.create {
    layer = 'Notification',
    name = 'H3UIParityStatus',
    type = ui.TYPE.Container,
    template = templates.boxSolid,
    props = {
      anchor = Vector2(0.5, 0),
      position = Vector2(0, 24),
      relativePosition = Vector2(0.5, 0),
    },
    content = ui.content {
      {
        template = templates.padding,
        content = ui.content {
          { type = ui.TYPE.Text, template = templates.textNormal, props = { text = statusText } },
        },
      },
    },
  }
end

---@param step string What the line waits for: capture, close, click, escape, ok, wait or done.
---@param text string
---@param layout? string
---@return nil
local function say(step, text, layout)
  statusText = text
  drawStatus()

  local fields = { step = step, text = text }
  if layout then fields.layout = layout end
  emit('prompt', 'show', fields)
end

---@param entry H3UI.ParityManifestEntry
---@return nil
local function sayCapturing(entry)
  if progressText then say('capture', progressText, entry.layout) end
end

---@param entry H3UI.ParityManifestEntry
---@param variant H3UI.ParityVariant
---@return nil
local function shoot(entry, variant)
  for attempt = 1, Attempts do
    hideStatus()
    waitSeconds(settleSeconds)
    emit('capture', 'shot', { attempt = attempt, layout = entry.layout, variant = variant })
    openmwDebug.takeScreenshot()
    waitSeconds(ClearSeconds)
    drawStatus()
    -- The engine writes one screenshot at a time, and drops a request made while it is writing.
    waitSeconds(shotSeconds)
  end
end

-- setMode with a window list disables the mode's other windows until a mode is next set without
-- one (scripts/omw/ui.lua, updateHidden). Setting no mode does not give them back, and a window
-- left disabled will not open for the player either, so they are given back before closing.
---@return nil
local function clearModes()
  if limitedMode then I.UI.setMode(limitedMode) end
  limitedMode = nil
  I.UI.setMode()
end

---@param mode string
---@param windows? string[]
---@return boolean opened
local function openMode(mode, windows)
  if windows then
    I.UI.setMode(mode, { windows = windows })
    limitedMode = mode
  else
    I.UI.setMode(mode)
  end

  return waitFor(function() return currentMode == mode end, OpenSeconds)
end

---@return boolean closed
local function closeModes()
  clearModes()
  -- The engine reports the modes a frame later, so the mode on record is still the one closed.
  waitSeconds(0)
  return waitFor(noMode, OpenSeconds)
end

---@return nil
local function destroyReconstruction()
  if not reconstruction then return end

  reconstruction:destroy()
  reconstruction = nil
end

-- The reconstruction over the screen as it stands, which is the screen the baseline captured.
---@param entry H3UI.ParityManifestEntry
---@return nil
local function captureReconstruction(entry)
  local build = reconstructions[entry.layout]
  if not build then return end

  reconstruction = ui.create(build(entry))
  shoot(entry, 'h3')
  destroyReconstruction()
end

---@param mode string
---@return string
local function didNotOpen(mode) return StrFormat('%s did not open', mode) end

---@param entry H3UI.ParityManifestEntry
---@return string? failure
local function captureMode(entry)
  local opens = entry.opens

  shoot(entry, 'baseline')
  if not openMode(opens.mode, opens.windows) then return didNotOpen(opens.mode) end

  shoot(entry, 'vanilla')
  if not closeModes() then return StrFormat('%s did not close', opens.mode) end

  captureReconstruction(entry)
end

-- A window about one object: a container's, or the dialogue with an actor. The engine opens it
-- over nothing, or beside the windows of inMode, which then stay up for the baseline and the
-- reconstruction so that only the window itself differs.
---@param entry H3UI.ParityManifestEntry
---@return string? failure
local function captureTarget(entry)
  local opens = entry.opens
  local mode, target =
    opens.mode, --[[@as string]]
    opens.target --[[@as string]]
  local object = nearestOf(target)
  if not object then return StrFormat('no %s is near the player', target) end

  I.UI.setMode(mode, { target = object })
  if not waitFor(function() return currentMode == mode end, OpenSeconds) then
    return didNotOpen(mode)
  end
  shoot(entry, 'vanilla')
  if not closeModes() then return StrFormat('%s did not close', mode) end

  local under = opens.inMode
  if under and not openMode(under, opens.windows) then return didNotOpen(under) end
  shoot(entry, 'baseline')
  captureReconstruction(entry)
  if under and not closeModes() then return StrFormat('%s did not close', under) end
end

-- The engine removes a character creation dialog only when the player clicks through it
-- (apps/openmw/mwgui/charactercreation.cpp). Setting no mode leaves it on screen, modal and out of
-- reach, where it keeps every other menu shut; setting its mode again makes a second one. So the
-- dialog opens once, and the run goes on when the engine reports that its mode has gone.
---@param entry H3UI.ParityManifestEntry
---@return string? failure
local function captureDialog(entry)
  local opens = entry.opens

  shoot(entry, 'baseline')
  if not openMode(opens.mode) then return didNotOpen(opens.mode) end

  openDialog = entry
  shoot(entry, 'vanilla')
  say(
    'close',
    StrFormat('%s: %s Click through any window that follows.', entry.layout, opens.closes),
    entry.layout
  )
  waitFor(noMode)
  openDialog = nil
  sayCapturing(entry)

  captureReconstruction(entry)
end

-- A message box shows only with the HUD (apps/openmw/mwgui/windowmanagerimp.cpp, setHudVisibility),
-- so the HUD is in all three variants. A hidden box still runs out its time.
---@param entry H3UI.ParityManifestEntry
---@return string? failure
local function captureMessage(entry)
  local text = entry.opens.text --[[@as string]]
  local seconds = #text * GetGmst 'fMessageTimePerChar' + 1

  I.UI.setHudVisibility(true)
  shoot(entry, 'baseline')
  ui.showMessage(text)
  shoot(entry, 'vanilla')
  I.UI.setHudVisibility(false)

  say(
    'wait',
    StrFormat('%s: waiting %d seconds for the message box to go.', entry.layout, MathCeil(seconds)),
    entry.layout
  )
  waitSeconds(seconds)
  sayCapturing(entry)

  I.UI.setHudVisibility(true)
  captureReconstruction(entry)
  I.UI.setHudVisibility(false)
end

-- An interactive message is no UI mode, and the engine reports nothing when it opens or closes.
-- It does pause the world. So outside a mode the fixture stops time instead of pausing, and
-- watches the engine's own pause. Inside a mode the mode pauses as well, and only the click on OK
-- can be seen.
--
-- The scene moves once when the pause gives way to stopped time, so the baseline is captured
-- after the message has gone, beside the reconstruction.
---@param entry H3UI.ParityManifestEntry
---@return string? failure
local function captureInteractiveMessage(entry)
  local opens = entry.opens
  local mode = opens.inMode

  if mode then
    if not openMode(mode) then return didNotOpen(mode) end
  else
    core.sendGlobalEvent 'H3UIParityHold'
    if not waitFor(worldRuns, OpenSeconds) then return 'the world stayed paused' end
  end

  I.UI.showInteractiveMessage(opens.text)
  if not mode and not waitFor(IsWorldPaused, OpenSeconds) then
    core.sendGlobalEvent 'H3UIParityPause'
    return 'the message did not open'
  end

  shoot(entry, 'vanilla')
  say('ok', StrFormat('%s: click OK.', entry.layout), entry.layout)

  if mode then
    waitClick()
  else
    waitFor(worldRuns)
    core.sendGlobalEvent 'H3UIParityPause'
    waitFor(IsWorldPaused, OpenSeconds)
  end

  sayCapturing(entry)
  shoot(entry, 'baseline')
  captureReconstruction(entry)
  if mode and not closeModes() then return StrFormat('%s did not close', mode) end
end

---@param entry H3UI.ParityManifestEntry
---@return string? failure
local function captureHud(entry)
  shoot(entry, 'baseline')
  I.UI.setHudVisibility(true)
  shoot(entry, 'vanilla')
  I.UI.setHudVisibility(false)

  captureReconstruction(entry)
end

-- No Lua call opens these windows, and the engine reports nothing when one opens. The fixture
-- opens the menu the window belongs to and takes the click that opens it as its sign. Escape
-- closes the window and then the menu, and the engine does report the menu closing.
--
-- A menu draws differently once it has been clicked: the button under the cursor is lit. So the
-- baseline is captured after the click, beside the reconstruction, with the menu opened afresh.
---@param entry H3UI.ParityManifestEntry
---@return string? failure
local function captureByHand(entry)
  local opens = entry.opens
  local mode = opens.inMode --[[@as string]]

  if not openMode(mode, opens.windows) then return didNotOpen(mode) end
  say('click', StrFormat('%s: %s', entry.layout, opens.steps), entry.layout)
  waitClick()
  shoot(entry, 'vanilla')

  say('escape', StrFormat('%s: press Escape until the menu closes.', entry.layout), entry.layout)
  waitFor(noMode)
  sayCapturing(entry)

  if not openMode(mode, opens.windows) then return didNotOpen(mode) end
  shoot(entry, 'baseline')
  captureReconstruction(entry)

  if not closeModes() then return StrFormat('%s did not close', mode) end
end

---@type table<string, fun(entry: H3UI.ParityManifestEntry): string?>
local CaptureByKind = {
  dialog = captureDialog,
  hud = captureHud,
  interactiveMessage = captureInteractiveMessage,
  manual = captureByHand,
  message = captureMessage,
  mode = captureMode,
  target = captureTarget,
}

-- Why the fixture cannot capture a layout as its manifest entry stands.
---@param entry H3UI.ParityManifestEntry
---@return string? reason
local function skipReason(entry)
  local opens = entry.opens

  if opens.kind == 'dialog' and not opens.closes then return 'no closing steps' end
  if opens.kind == 'manual' and not opens.inMode then return 'no menu to open it from' end
end

---@return nil
local function recordConditions()
  local screenSize = ui.screenSize()
  local windowsLayer = ui.layers[ui.layers.indexOf 'Windows']

  emit('conditions', 'record', { apiRevision = core.API_REVISION })
  emit('conditions', 'record', { screen = StrFormat('%gx%g', screenSize.x, screenSize.y) })
  emit(
    'conditions',
    'record',
    { windowsLayer = StrFormat('%gx%g', windowsLayer.size.x, windowsLayer.size.y) }
  )
  emit('conditions', 'record', { content = TableConcat(ContentFiles.list, ';') })
  emit('conditions', 'record', { messageTimePerChar = GetGmst 'fMessageTimePerChar' })
  emit('conditions', 'record', { settleSeconds = settleSeconds, shotSeconds = shotSeconds })
end

---@param options H3UI.ParityCaptureOptions
---@return H3UI.ParityManifestEntry[]
local function selectEntries(options)
  local wanted = options.layouts
  if not wanted then return manifest end

  local names = {}
  for index = 1, #wanted do
    names[wanted[index]] = true
  end

  local entries = {}
  for index = 1, #manifest do
    local entry = manifest[index]
    if names[entry.layout] then entries[#entries + 1] = entry end
  end

  return entries
end

---@return string[]
local function unexpectedContent()
  local list = ContentFiles.list
  local unexpected = {}
  for index = 1, #list do
    if not AllowedContent[list[index]] then unexpected[#unexpected + 1] = list[index] end
  end

  return unexpected
end

---@return nil
local function finish()
  local dialog = openDialog
  openDialog = nil
  progressText = nil
  statusText = nil

  hideStatus()
  destroyReconstruction()
  -- Clearing the mode would strand an open dialog, so its mode stays for it to be clicked through.
  if not dialog then clearModes() end
  I.UI.setHudVisibility(hudWasVisible)
  core.sendGlobalEvent 'H3UIParityUnpause'
  runner = nil

  if dialog then
    ui.showMessage(StrFormat('%s is still open. %s', dialog.layout, dialog.opens.closes))
  end
end

---@param entries H3UI.ParityManifestEntry[]
---@return nil
local function captureAll(entries)
  if not noMode() then
    say('close', 'H3UI parity: close the console and every menu to start.')
    waitFor(noMode)
  end

  hudWasVisible = I.UI.isHudVisible()
  I.UI.setHudVisibility(false)
  core.sendGlobalEvent 'H3UIParityPause'
  recordConditions()

  local captured = 0
  for index = 1, #entries do
    local entry = entries[index]
    local layout = entry.layout
    local reason = skipReason(entry)

    if reason then
      emit('layout', 'skip', { layout = layout, reason = reason })
    else
      emit('layout', 'start', { layout = layout })
      progressText =
        StrFormat('H3UI parity, %d of %d: capturing %s. Hands off.', index, #entries, layout)
      sayCapturing(entry)

      local failure = CaptureByKind[entry.opens.kind](entry)
      if failure then
        emit('layout', 'fail', { layout = layout, reason = failure })
        clearModes()
        waitSeconds(settleSeconds)
      else
        captured = captured + 1
        emit('layout', 'done', { layout = layout })
      end
    end
  end

  emit('run', 'done', { captured = captured, layouts = #entries })
  ui.showMessage(StrFormat('H3UI parity: captured %d of %d layouts.', captured, #entries))
end

---@param options? H3UI.ParityCaptureOptions
---@return nil
local function run(options)
  options = options or EmptyOptions

  if runner then return emit('run', 'refuse', { reason = 'running' }) end

  local unexpected = unexpectedContent()
  if #unexpected > 0 then
    local files = TableConcat(unexpected, ', ')
    emit('run', 'refuse', { content = files, reason = 'content' })
    ui.showMessage(StrFormat('H3UI parity needs vanilla content only. Unload: %s', files))
    return
  end

  settleSeconds = options.settleSeconds or DefaultSettleSeconds
  shotSeconds = options.shotSeconds or DefaultShotSeconds
  currentMode = I.UI.getMode()
  local entries = selectEntries(options)

  runner = CoroutineCreate(function() captureAll(entries) end)
  emit('run', 'start', { layouts = #entries })
end

---@return nil
local function stop()
  if not runner then return end

  emit('run', 'stop')
  finish()
end

return {
  interfaceName = 'H3UIParity',
  ---@type openmw.interfaces.H3UIParity
  interface = {
    run = run,
    stop = stop,
  },
  engineHandlers = {
    ---@return nil
    onFrame = function()
      if not runner then return end

      local resumed, problem = CoroutineResume(runner)
      if not resumed or CoroutineStatus(runner) == 'dead' then finish() end
      if not resumed then
        local reason = ToString(problem)
        emit('run', 'error', { reason = reason })
        ui.showMessage(StrFormat('H3UI parity stopped on an error: %s', reason))
      end
    end,
  },
  eventHandlers = {
    -- The engine sends this for every change of UI mode, a menu closed by hand included.
    ---@param data { newMode?: string }
    ---@return nil
    UiModeChanged = function(data) currentMode = data.newMode end,
  },
}
