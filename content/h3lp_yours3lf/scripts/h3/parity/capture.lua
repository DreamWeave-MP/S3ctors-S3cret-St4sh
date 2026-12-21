---@omw-context player

local I = require 'openmw.interfaces'
local core = require 'openmw.core'
local input = require 'openmw.input'
local openmwDebug = require 'openmw.debug'
local ui = require 'openmw.ui'

local manifest = require 'scripts.h3.parity.manifest'
local reconstructions = require 'scripts.h3.parity.reconstructions'
local trace = require 'scripts.s3.fixtures.trace'

local CoroutineCreate, CoroutineResume, CoroutineStatus, CoroutineYield, MathMax, StrFormat, TableConcat, ToString =
  coroutine.create,
  coroutine.resume,
  coroutine.status,
  coroutine.yield,
  math.max,
  string.format,
  table.concat,
  tostring

local ContentFiles, GetGmst, GetRealTime, IsKeyPressed =
  core.contentFiles, core.getGMST, core.getRealTime, input.isKeyPressed

local InfoColor, InsertKey = ui.CONSOLE_COLOR.Info, input.KEY.Insert

local Fixture, Context = 'h3ui_parity', 'player'
local Attempts, DefaultMessageSeconds, DefaultSettleFrames = 2, 15, 10
---@type H3UI.ParityVariant[]
local Variants = { 'baseline', 'vanilla', 'h3' }
local EmptyOptions, NoWindows = {}, {}
local DialogClose =
  'Close %s: %s Click through any character creation window that follows, then press Insert.'

-- The engine adds builtin.omwscripts before every configured file (apps/openmw/main.cpp).
local AllowedContent = {
  ['bloodmoon.esm'] = true,
  ['builtin.omwscripts'] = true,
  ['h3-parity.omwscripts'] = true,
  ['h3lp yours3lf.esp'] = true,
  ['morrowind.esm'] = true,
  ['tribunal.esm'] = true,
}

local sequence = 0
local quietUntil = 0
local messageSeconds = DefaultMessageSeconds
local settleFrames = DefaultSettleFrames
local hudWasVisible = true

---@type thread?
local runner
---@type openmw.ui.Element?
local reconstruction
-- The mode last set with a window list, while its other windows are still disabled.
---@type string?
local limitedMode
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

---@param frames integer
---@return nil
local function waitFrames(frames)
  for _ = 1, frames do
    CoroutineYield()
  end
end

---@return nil
local function waitQuiet()
  while GetRealTime() < quietUntil do
    CoroutineYield()
  end
end

---@return nil
local function waitInsert()
  local wasDown = IsKeyPressed(InsertKey)
  while true do
    CoroutineYield()

    local down = IsKeyPressed(InsertKey)
    if down and not wasDown then return end

    wasDown = down
  end
end

-- A message box stays for its length times fMessageTimePerChar (apps/openmw/mwgui/messagebox.cpp),
-- and the screenshot's own "saved as" box is one too. No capture starts before both have closed.
---@param seconds number
---@return nil
local function expectMessage(seconds) quietUntil = MathMax(quietUntil, GetRealTime() + seconds) end

---@param text string
---@return nil
local function expectMessageText(text) expectMessage(#text * GetGmst 'fMessageTimePerChar' + 1) end

---@param text string
---@return nil
local function announce(text)
  ui.showMessage(text)
  ui.printToConsole(text, InfoColor)
  expectMessageText(text)
  emit('announce', 'show', { text = text })
end

---@param entry H3UI.ParityManifestEntry
---@param variant H3UI.ParityVariant
---@param attempt integer
---@return nil
local function shoot(entry, variant, attempt)
  waitFrames(settleFrames)
  emit('capture', 'shot', { attempt = attempt, layout = entry.layout, variant = variant })
  openmwDebug.takeScreenshot()
  expectMessage(messageSeconds)

  -- takeScreenshot captures the next frame, so the window stays up a little longer.
  waitFrames(settleFrames)
end

---@param entry H3UI.ParityManifestEntry
---@return string?
local function backgroundMode(entry)
  local opens = entry.opens
  if opens.kind == 'mode' then return opens.mode end

  return opens.inMode
end

---@param mode string
---@param windows string[]
---@return nil
local function setLimitedMode(mode, windows)
  I.UI.setMode(mode, { windows = windows })
  limitedMode = mode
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

---@param entry H3UI.ParityManifestEntry
---@return nil
local function showBackground(entry)
  local mode = backgroundMode(entry)
  if mode then
    setLimitedMode(mode, NoWindows)
  else
    I.UI.setMode()
  end
end

---@param entry H3UI.ParityManifestEntry
---@return nil
local function showVanilla(entry)
  local opens = entry.opens
  local kind = opens.kind

  if kind == 'mode' then
    if opens.windows then
      setLimitedMode(opens.mode, opens.windows)
    else
      I.UI.setMode(opens.mode, EmptyOptions)
    end
  elseif kind == 'message' then
    I.UI.setMode()
    ui.showMessage(opens.text)
    expectMessageText(opens.text)
  elseif kind == 'interactiveMessage' then
    showBackground(entry)
    I.UI.showInteractiveMessage(opens.text)
  elseif kind == 'hud' then
    I.UI.setMode()
    I.UI.setHudVisibility(true)
  end
end

---@param entry H3UI.ParityManifestEntry
---@return nil
local function closeVanilla(entry)
  local kind = entry.opens.kind

  if kind == 'mode' then
    clearModes()
  elseif kind == 'interactiveMessage' then
    announce 'Click OK, then press Insert.'
    waitInsert()
    clearModes()
  elseif kind == 'hud' then
    I.UI.setHudVisibility(false)
  end
end

---@param entry H3UI.ParityManifestEntry
---@return nil
local function showReconstruction(entry)
  reconstruction = ui.create(reconstructions[entry.layout](entry))
end

---@return nil
local function destroyReconstruction()
  if not reconstruction then return end

  reconstruction:destroy()
  reconstruction = nil
end

---@param entry H3UI.ParityManifestEntry
---@param variant H3UI.ParityVariant
---@return nil
local function showVariant(entry, variant)
  if variant == 'vanilla' then return showVanilla(entry) end

  showBackground(entry)
  if variant == 'h3' then showReconstruction(entry) end
end

---@param entry H3UI.ParityManifestEntry
---@param variant H3UI.ParityVariant
---@return nil
local function closeVariant(entry, variant)
  if variant == 'vanilla' then return closeVanilla(entry) end

  destroyReconstruction()
  clearModes()
end

---@param entry H3UI.ParityManifestEntry
---@return nil
local function captureAutomatically(entry)
  for index = 1, #Variants do
    local variant = Variants[index]

    if variant ~= 'h3' or reconstructions[entry.layout] then
      for attempt = 1, Attempts do
        waitQuiet()
        showVariant(entry, variant)
        shoot(entry, variant, attempt)
        closeVariant(entry, variant)
      end
    end
  end
end

-- The reconstruction over the screen as it stands, for a layout whose baseline has no mode.
---@param entry H3UI.ParityManifestEntry
---@return nil
local function captureReconstruction(entry)
  if not reconstructions[entry.layout] then return end

  for attempt = 1, Attempts do
    waitQuiet()
    showReconstruction(entry)
    shoot(entry, 'h3', attempt)
    destroyReconstruction()
  end
end

-- No Lua call opens these windows, and the player cannot act while the world is paused, so the
-- world runs while the steps are followed by hand and pauses again for each capture.
---@param entry H3UI.ParityManifestEntry
---@return nil
local function captureByHand(entry)
  for attempt = 1, Attempts do
    waitQuiet()
    core.sendGlobalEvent 'H3UIParityUnpause'
    announce(StrFormat('Open %s: %s Then press Insert.', entry.layout, entry.opens.steps))
    waitInsert()

    core.sendGlobalEvent 'H3UIParityPause'
    waitQuiet()
    shoot(entry, 'vanilla', attempt)

    announce(StrFormat('Close %s, then press Insert.', entry.layout))
    waitInsert()
  end

  for attempt = 1, Attempts do
    waitQuiet()
    shoot(entry, 'baseline', attempt)
  end

  captureReconstruction(entry)
end

-- The engine removes a character creation dialog only when the player clicks through it
-- (apps/openmw/mwgui/charactercreation.cpp). Setting no mode leaves it on screen, modal and out of
-- reach, where it keeps every other menu shut; setting its mode again makes a second one. So no
-- mode stands in for the baseline, the dialog opens once for both vanilla captures, and it is
-- closed by hand.
---@param entry H3UI.ParityManifestEntry
---@return nil
local function captureDialog(entry)
  clearModes()
  for attempt = 1, Attempts do
    waitQuiet()
    shoot(entry, 'baseline', attempt)
  end

  waitQuiet()
  I.UI.setMode(entry.opens.mode)
  openDialog = entry
  for attempt = 1, Attempts do
    waitQuiet()
    shoot(entry, 'vanilla', attempt)
  end

  announce(StrFormat(DialogClose, entry.layout, entry.opens.closes))
  waitInsert()
  openDialog = nil

  captureReconstruction(entry)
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
  emit('conditions', 'record', { messageSeconds = messageSeconds, settleFrames = settleFrames })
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

  messageSeconds = options.messageSeconds or DefaultMessageSeconds
  settleFrames = options.settleFrames or DefaultSettleFrames
  local entries = selectEntries(options)

  runner = CoroutineCreate(function()
    announce 'H3UI parity: close the console, then press Insert to start.'
    waitInsert()

    hudWasVisible = I.UI.isHudVisible()
    I.UI.setHudVisibility(false)
    core.sendGlobalEvent 'H3UIParityPause'
    recordConditions()

    for index = 1, #entries do
      local entry = entries[index]
      local opens = entry.opens

      if opens.kind == 'dialog' and not opens.closes then
        emit('layout', 'skip', { layout = entry.layout, reason = 'no closing steps' })
      else
        emit('layout', 'start', { layout = entry.layout })

        if opens.kind == 'manual' then
          captureByHand(entry)
        elseif opens.kind == 'dialog' then
          captureDialog(entry)
        else
          captureAutomatically(entry)
        end

        emit('layout', 'done', { layout = entry.layout })
      end
    end

    waitQuiet()
    emit('run', 'done', { layouts = #entries })
  end)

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
}
