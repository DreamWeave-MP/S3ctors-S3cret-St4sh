---@omw-context none

local StrFormat, TableConcat = string.format, table.concat

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_parity_capture%.lua$' or '.'

package.path = StrFormat('%s/content/h3lp_yours3lf/?.lua;%s', root, package.path)

local FrameSeconds = 0.1

local calls = {}
local traces = {}
local shotTimes = {}
local statusTexts = {}
local statusShown = 0
local now = 0
local hudVisible = true
local mouseDown = false
local tagPaused = false
local messageOpen = false
-- The mode the engine has on top, the modes it has yet to report, and the modes that never open.
local engineMode
local pendingModes = {}
local stuckModes = {}
local contentList =
  { 'builtin.omwscripts', 'morrowind.esm', 'tribunal.esm', 'bloodmoon.esm', 'h3-parity.omwscripts' }

local function record(call) calls[#calls + 1] = call end

local function windowsText(options)
  if not options then return '' end
  if options.target then return StrFormat(' on %s', options.target.recordId) end
  return StrFormat(' %s', TableConcat(options.windows, ','))
end

package.preload['openmw.core'] = function()
  return {
    API_REVISION = 160,
    contentFiles = { list = contentList },
    getGMST = function(name)
      assert(name == 'fMessageTimePerChar')
      return 0.1
    end,
    getRealTime = function() return now end,
    isWorldPaused = function() return tagPaused or messageOpen end,
    sendGlobalEvent = function(name)
      record(name)
      tagPaused = name == 'H3UIParityPause'
    end,
  }
end
package.preload['openmw.input'] = function()
  return {
    isMouseButtonPressed = function(button)
      assert(button == 1)
      return mouseDown
    end,
  }
end
package.preload['openmw.debug'] = function()
  return {
    takeScreenshot = function()
      record(statusShown == 0 and 'screenshot' or 'screenshot over the status line')
      shotTimes[#shotTimes + 1] = now
    end,
  }
end
package.preload['openmw.util'] = function()
  return { vector2 = function(x, y) return { x = x, y = y } end }
end
package.preload['openmw.ui'] = function()
  local windowsLayer = { size = { x = 1280, y = 720 } }
  return {
    TYPE = { Container = 'Container', Text = 'Text' },
    content = function(children) return children end,
    create = function(layout)
      if layout.name == 'H3UIParityStatus' then
        assert(layout.layer == 'Notification')
        statusShown = statusShown + 1
        statusTexts[#statusTexts + 1] = layout.content[1].content[1].props.text
        return { destroy = function() statusShown = statusShown - 1 end }
      end

      record(StrFormat('create %s', layout.name))
      return { destroy = function() record(StrFormat('destroy %s', layout.name)) end }
    end,
    layers = setmetatable({ windowsLayer }, {
      __index = { indexOf = function(name) return name == 'Windows' and 1 or nil end },
    }),
    screenSize = function() return { x = 1280, y = 720 } end,
    showMessage = function(text) record(StrFormat('message %s', text)) end,
  }
end
package.preload['openmw.interfaces'] = function()
  return {
    MWUI = { templates = { boxSolid = {}, padding = {}, textNormal = {} } },
    UI = {
      getMode = function() return engineMode end,
      isHudVisible = function() return hudVisible end,
      setHudVisibility = function(visible)
        hudVisible = visible
        record(StrFormat('hud %s', tostring(visible)))
      end,
      setMode = function(mode, options)
        record(StrFormat('mode %s%s', tostring(mode), windowsText(options)))
        if not stuckModes[tostring(mode)] then pendingModes[#pendingModes + 1] = mode or false end
      end,
      showInteractiveMessage = function(text)
        record(StrFormat('interactive %s', text))
        messageOpen = true
      end,
    },
  }
end
package.preload['scripts.s3.fixtures.trace'] = function()
  return { emit = function(fields) traces[#traces + 1] = fields end }
end

-- The containers and actors in the loaded cells, by record.
local near = {}
package.preload['scripts.h3.parity.target'] = function()
  return function(recordId) return near[recordId] end
end

local reconstructions = {}
package.preload['scripts.h3.parity.reconstructions'] = function() return reconstructions end

local function reconstruct(layout)
  reconstructions[layout] = function(entry)
    assert(entry.layout == layout)
    return { name = StrFormat('%s reconstruction', layout) }
  end
end

local Capture = require 'scripts.h3.parity.capture'
local onFrame = Capture.engineHandlers.onFrame
local onModeChanged = Capture.eventHandlers.UiModeChanged
local Parity = Capture.interface

assert(Capture.interfaceName == 'H3UIParity')

local function reset()
  calls = {}
  traces = {}
  shotTimes = {}
  statusTexts = {}
  stuckModes = {}
  near = {
    ['chargen class'] = { recordId = 'chargen class' },
    com_basket_01_chpfood = { recordId = 'com_basket_01_chpfood' },
  }
  for layout in next, reconstructions do
    reconstructions[layout] = nil
  end
end

-- One frame as the engine runs it: the modes set last frame are reported, then the scripts run.
local function frames(count)
  for _ = 1, count do
    local reported = pendingModes
    pendingModes = {}
    for index = 1, #reported do
      engineMode = reported[index] or nil
      onModeChanged { newMode = engineMode }
    end

    now = now + FrameSeconds
    onFrame()
  end
end

local function lastRunPhase()
  for index = #traces, 1, -1 do
    local trace = traces[index]
    if trace.event == 'run' then return trace.phase end
  end
end

local function shots()
  local count = 0
  for index = 1, #calls do
    if calls[index] == 'screenshot' then count = count + 1 end
  end
  return count
end

local function lastStatus() return statusTexts[#statusTexts] end

local function runUntil(reached, what)
  for _ = 1, 2000 do
    if reached() then return end
    frames(1)
  end
  error(StrFormat('the run never reached: %s', what))
end

local function finishRun()
  runUntil(function() return lastRunPhase() ~= 'start' end, 'its end')
  -- The frame the run ends on puts the game back.
  frames(1)
end

local function waitsWithoutCapturing()
  local before = shots()
  frames(100)
  assert(shots() == before, 'a capture was taken while the run should wait')
end

local function click()
  mouseDown = true
  frames(1)
  mouseDown = false
  frames(1)
end

local function closeByHand() pendingModes[#pendingModes + 1] = false end

local function shotTraces()
  local taken = {}
  for index = 1, #traces do
    local trace = traces[index]
    if trace.event == 'capture' then
      taken[#taken + 1] = StrFormat('%s %s %d', trace.layout, trace.variant, trace.attempt)
    end
  end
  return TableConcat(taken, '|')
end

local function tracesOf(event, phase)
  local found = {}
  for index = 1, #traces do
    local trace = traces[index]
    if trace.event == event and trace.phase == phase then found[#found + 1] = trace end
  end
  return found
end

local function callsText() return TableConcat(calls, '|') end

local function firstIndexOf(call)
  for index = 1, #calls do
    if calls[index] == call then return index end
  end
  error(StrFormat('no call: %s', call))
end

local function lastIndexOf(call)
  for index = #calls, 1, -1 do
    if calls[index] == call then return index end
  end
  error(StrFormat('no call: %s', call))
end

local function testRefusesUnexpectedContent()
  reset()
  contentList[#contentList + 1] = 'tamriel_data.esm'
  Parity.run()
  contentList[#contentList] = nil

  assert(traces[1].event == 'run' and traces[1].phase == 'refuse')
  assert(traces[1].content == 'tamriel_data.esm')
  assert(calls[1] == 'message H3UI parity needs vanilla content only. Unload: tamriel_data.esm')

  frames(5)
  assert(#calls == 1)
end

local function testAllowsTheFileThatStartsARun()
  reset()
  contentList[#contentList + 1] = 'h3-parity-auto.omwscripts'
  Parity.run { layouts = { 'wait_dialog' } }
  contentList[#contentList] = nil

  assert(lastRunPhase() == 'start')
  finishRun()
end

local function testStartsAtOnceWithNoMenuOpen()
  reset()
  Parity.run { layouts = { 'wait_dialog' } }
  frames(1)

  assert(calls[1] == 'hud false')
  assert(calls[2] == 'H3UIParityPause')
  assert(lastStatus() == 'H3UI parity, 1 of 1: capturing wait_dialog. Hands off.')

  finishRun()
  assert(shots() == 4)
end

local function testWaitsForTheConsoleToClose()
  reset()
  engineMode = 'Console'
  Parity.run { layouts = { 'wait_dialog' } }
  frames(1)

  assert(lastStatus() == 'H3UI parity: close the console and every menu to start.')
  waitsWithoutCapturing()
  assert(#calls == 0)

  closeByHand()
  finishRun()
  assert(shots() == 4)
end

local function testCapturesAModeOverABareBaseline()
  reset()
  Parity.run { layouts = { 'wait_dialog' } }
  finishRun()

  assert(
    shotTraces()
      == 'wait_dialog baseline 1|wait_dialog baseline 2|wait_dialog vanilla 1|wait_dialog vanilla 2'
  )

  local expected = TableConcat({
    'hud false',
    'H3UIParityPause',
    'screenshot',
    'screenshot',
    'mode Rest',
    'screenshot',
    'screenshot',
    'mode nil',
    'message H3UI parity: captured 1 of 1 layouts.',
    'mode nil',
    'hud true',
    'H3UIParityUnpause',
  }, '|')
  assert(callsText() == expected, callsText())

  local done = tracesOf('run', 'done')[1]
  assert(done.captured == 1 and done.layouts == 1)
end

local function testKeepsTheStatusLineOutOfEveryCapture()
  reset()
  reconstruct 'messagebox'
  Parity.run { layouts = { 'wait_dialog', 'messagebox' } }
  finishRun()

  assert(shots() == 10, callsText())
  assert(statusShown == 0)
end

local function testLeavesTheEngineTimeToWriteEachCapture()
  reset()
  Parity.run { layouts = { 'wait_dialog' }, settleSeconds = 0.4, shotSeconds = 2 }
  finishRun()

  assert(#shotTimes == 4)
  for index = 2, #shotTimes do
    assert(shotTimes[index] - shotTimes[index - 1] >= 2.4 - FrameSeconds)
  end
end

local function testGoesOnWhenAModeDoesNotOpen()
  reset()
  stuckModes.Rest = true
  Parity.run { layouts = { 'wait_dialog', 'messagebox' } }
  finishRun()

  local failed = tracesOf('layout', 'fail')
  assert(#failed == 1)
  assert(failed[1].layout == 'wait_dialog' and failed[1].reason == 'Rest did not open')

  -- The baseline was captured, the window was not, and the next layout ran.
  assert(shotTraces():find('wait_dialog vanilla', 1, true) == nil)
  assert(shotTraces():find('messagebox vanilla 2', 1, true))

  local done = tracesOf('run', 'done')[1]
  assert(done.captured == 1 and done.layouts == 2)
  assert(calls[#calls - 3] == 'message H3UI parity: captured 1 of 2 layouts.')
end

local function testOpensAWindowOnItsObjectBesideTheWindowsItComesWith()
  reset()
  reconstruct 'container_window'
  Parity.run { layouts = { 'container_window' } }
  finishRun()

  -- The engine shows the inventory beside a container, so the inventory is up for the baseline
  -- and the reconstruction, and only the container's own window differs.
  assert(shotTraces() == TableConcat({
    'container_window vanilla 1',
    'container_window vanilla 2',
    'container_window baseline 1',
    'container_window baseline 2',
    'container_window h3 1',
    'container_window h3 2',
  }, '|'), shotTraces())

  local expected = TableConcat({
    'hud false',
    'H3UIParityPause',
    'mode Container on com_basket_01_chpfood',
    'screenshot',
    'screenshot',
    'mode nil',
    'mode Interface Inventory',
    'screenshot',
    'screenshot',
    'create container_window reconstruction',
    'screenshot',
    'screenshot',
    'destroy container_window reconstruction',
    'mode Interface',
    'mode nil',
  }, '|')
  assert(callsText():sub(1, #expected) == expected, callsText())
end

local function testOpensADialogueOverABareScreen()
  reset()
  Parity.run { layouts = { 'dialogue_window' } }
  finishRun()

  local expected = TableConcat({
    'hud false',
    'H3UIParityPause',
    'mode Dialogue on chargen class',
    'screenshot',
    'screenshot',
    'mode nil',
    'screenshot',
    'screenshot',
    'message H3UI parity: captured 1 of 1 layouts.',
  }, '|')
  assert(callsText():sub(1, #expected) == expected, callsText())
end

local function testFailsAWindowWhoseObjectIsNotNear()
  reset()
  near = {}
  Parity.run { layouts = { 'container_window', 'dialogue_window' } }
  finishRun()

  local failed = tracesOf('layout', 'fail')
  assert(#failed == 2)
  assert(failed[1].reason == 'no com_basket_01_chpfood is near the player', failed[1].reason)
  assert(failed[2].reason == 'no chargen class is near the player', failed[2].reason)
  assert(shotTraces() == '', shotTraces())
end

local function testFailsAWindowThatDoesNotOpenOnItsObject()
  reset()
  stuckModes.Container = true
  Parity.run { layouts = { 'container_window' } }
  finishRun()

  local failed = tracesOf('layout', 'fail')
  assert(#failed == 1 and failed[1].reason == 'Container did not open', failed[1].reason)
  assert(shotTraces() == '', shotTraces())
end

local function testShowsAMessageWithTheHud()
  reset()
  reconstruct 'messagebox'
  Parity.run { layouts = { 'messagebox' } }
  finishRun()

  assert(
    shotTraces()
      == 'messagebox baseline 1|messagebox baseline 2|messagebox vanilla 1|messagebox vanilla 2|messagebox h3 1|messagebox h3 2'
  )

  local expected = TableConcat({
    'hud false',
    'H3UIParityPause',
    'hud true',
    'screenshot',
    'screenshot',
    'message H3UI parity: the message box reference.',
    'screenshot',
    'screenshot',
    'hud false',
    'hud true',
    'create messagebox reconstruction',
    'screenshot',
    'screenshot',
    'destroy messagebox reconstruction',
    'hud false',
    'message H3UI parity: captured 1 of 1 layouts.',
    'mode nil',
    'hud true',
    'H3UIParityUnpause',
  }, '|')
  assert(callsText() == expected, callsText())
end

local function testWaitsOutTheMessageBeforeItsReconstruction()
  reset()
  reconstruct 'messagebox'
  Parity.run { layouts = { 'messagebox' } }
  runUntil(function() return shots() == 4 end, 'the vanilla captures')
  runUntil(function() return calls[#calls] == 'hud false' end, 'the hidden HUD')

  local hidden = now
  assert(lastStatus() == 'messagebox: waiting 5 seconds for the message box to go.')
  runUntil(
    function() return calls[#calls] == 'create messagebox reconstruction' end,
    'the HUD again'
  )

  -- 39 characters at 0.1 seconds each, and one second more.
  assert(now - hidden >= 4.9 - FrameSeconds)
  finishRun()
end

local function testWatchesTheWorldPauseForAnInteractiveMessage()
  reset()
  reconstruct 'interactive_messagebox'
  Parity.run { layouts = { 'interactive_messagebox' } }
  runUntil(function() return shots() == 2 end, 'the vanilla captures')

  assert(calls[3] == 'H3UIParityHold')
  assert(calls[4] == 'interactive H3UI parity: the interactive message reference.')
  runUntil(
    function() return lastStatus() == 'interactive_messagebox: click OK.' end,
    'the request to click OK'
  )
  waitsWithoutCapturing()
  assert(calls[#calls] == 'screenshot')

  messageOpen = false
  finishRun()

  assert(
    shotTraces()
      == 'interactive_messagebox vanilla 1|interactive_messagebox vanilla 2|interactive_messagebox baseline 1|interactive_messagebox baseline 2|interactive_messagebox h3 1|interactive_messagebox h3 2'
  )
  -- The world is paused again before the baseline, which the reconstruction is drawn over.
  assert(calls[7] == 'H3UIParityPause')
  assert(calls[8] == 'screenshot' and calls[9] == 'screenshot')
  assert(calls[10] == 'create interactive_messagebox reconstruction')
end

local function testFailsAnInteractiveMessageThatDoesNotOpen()
  reset()
  local show = package.loaded['openmw.interfaces'].UI.showInteractiveMessage
  package.loaded['openmw.interfaces'].UI.showInteractiveMessage = function() record 'interactive' end
  Parity.run { layouts = { 'interactive_messagebox' } }
  finishRun()
  package.loaded['openmw.interfaces'].UI.showInteractiveMessage = show

  local failed = tracesOf('layout', 'fail')[1]
  assert(failed.reason == 'the message did not open')
  assert(shots() == 0)
  -- The fixture's own pause is back before the run goes on.
  assert(calls[lastIndexOf 'interactive' + 1] == 'H3UIParityPause')
end

local function testTakesAClickAsTheSignThatAWindowIsOpen()
  reset()
  reconstruct 'count_window'
  Parity.run { layouts = { 'count_window' } }
  runUntil(
    function() return lastStatus() == 'count_window: Click the stack of five Ash Yams.' end,
    'the request to click'
  )

  assert(calls[3] == 'mode Interface Inventory')
  waitsWithoutCapturing()

  click()
  runUntil(
    function() return lastStatus() == 'count_window: press Escape until the menu closes.' end,
    'the request to close'
  )
  assert(shotTraces() == 'count_window vanilla 1|count_window vanilla 2')
  waitsWithoutCapturing()

  closeByHand()
  finishRun()

  assert(
    shotTraces()
      == 'count_window vanilla 1|count_window vanilla 2|count_window baseline 1|count_window baseline 2|count_window h3 1|count_window h3 2'
  )

  -- The baseline and the reconstruction share the menu, opened afresh after the click.
  local expected = TableConcat({
    'hud false',
    'H3UIParityPause',
    'mode Interface Inventory',
    'screenshot',
    'screenshot',
    'mode Interface Inventory',
    'screenshot',
    'screenshot',
    'create count_window reconstruction',
    'screenshot',
    'screenshot',
    'destroy count_window reconstruction',
    'mode Interface',
    'mode nil',
    'message H3UI parity: captured 1 of 1 layouts.',
    'mode nil',
    'hud true',
    'H3UIParityUnpause',
  }, '|')
  assert(callsText() == expected, callsText())
end

local function testSaysWhatEachStepWaitsFor()
  reset()
  Parity.run { layouts = { 'count_window' } }
  runUntil(function() return #tracesOf('prompt', 'show') == 2 end, 'the request to click')
  click()
  runUntil(function() return #tracesOf('prompt', 'show') == 3 end, 'the request to close')
  closeByHand()
  finishRun()

  local prompts = tracesOf('prompt', 'show')
  local steps = {}
  for index = 1, #prompts do
    assert(prompts[index].layout == 'count_window')
    steps[index] = prompts[index].step
  end
  assert(TableConcat(steps, '|') == 'capture|click|escape|capture')
end

local function testOpensADialogOnceAndWaitsForItToClose()
  reset()
  reconstruct 'text_input'
  Parity.run { layouts = { 'text_input' } }
  runUntil(function() return shots() == 4 end, 'the vanilla captures')
  runUntil(
    function()
      return lastStatus()
        == 'text_input: Type a name and click OK. Click through any window that follows.'
    end,
    'the request to close the dialog'
  )
  waitsWithoutCapturing()

  -- Another character creation window follows, and the run waits for that one too.
  pendingModes[#pendingModes + 1] = 'ChargenRace'
  waitsWithoutCapturing()

  closeByHand()
  finishRun()

  assert(firstIndexOf 'mode ChargenName' == lastIndexOf 'mode ChargenName')
  assert(firstIndexOf 'mode ChargenName' == 5)
  assert(
    shotTraces()
      == 'text_input baseline 1|text_input baseline 2|text_input vanilla 1|text_input vanilla 2|text_input h3 1|text_input h3 2'
  )
end

local function testLeavesAnOpenDialogItsModeWhenStopped()
  reset()
  Parity.run { layouts = { 'text_input' } }
  runUntil(function() return shots() == 4 end, 'the vanilla captures')
  frames(30)

  local before = #calls
  Parity.stop()

  assert(calls[before + 1] == 'hud true', callsText())
  assert(calls[before + 2] == 'H3UIParityUnpause')
  assert(calls[before + 3] == 'message text_input is still open. Type a name and click OK.')
  assert(statusShown == 0)

  closeByHand()
  frames(1)
end

local function testSkipsWhatItHasNoWayToCapture()
  reset()
  Parity.run { layouts = { 'chargen_race', 'companion_window', 'wait_dialog' } }
  finishRun()

  local skipped = tracesOf('layout', 'skip')
  assert(#skipped == 2)
  assert(skipped[1].layout == 'companion_window' and skipped[1].reason == 'no menu to open it from')
  assert(skipped[2].layout == 'chargen_race' and skipped[2].reason == 'no closing steps')
  assert(shotTraces():find('wait_dialog vanilla 2', 1, true))
end

local function testGivesBackTheWindowsWhenStopped()
  reset()
  Parity.run { layouts = { 'count_window' } }
  runUntil(
    function() return lastStatus() == 'count_window: Click the stack of five Ash Yams.' end,
    'the request to click'
  )

  local before = #calls
  Parity.stop()

  assert(calls[before + 1] == 'mode Interface')
  assert(calls[before + 2] == 'mode nil')
  assert(calls[before + 3] == 'hud true')
  assert(calls[before + 4] == 'H3UIParityUnpause')
  assert(statusShown == 0)
  frames(2)
end

local function testLeavesTheGameUsableWhenARunFails()
  reset()
  reconstructions.messagebox = function() error 'no themes' end
  Parity.run { layouts = { 'messagebox' } }
  finishRun()

  local failure = tracesOf('run', 'error')[1]
  assert(failure.reason:find('no themes', 1, true))
  assert(calls[#calls]:find('message H3UI parity stopped on an error: ', 1, true) == 1)
  assert(calls[#calls - 1] == 'H3UIParityUnpause')
  assert(calls[#calls - 2] == 'hud true')
  assert(statusShown == 0)
end

local function testRecordsTheConditions()
  reset()
  Parity.run { layouts = { 'wait_dialog' }, settleSeconds = 0.3, shotSeconds = 2 }
  frames(1)

  local recorded = {}
  local conditions = tracesOf('conditions', 'record')
  for index = 1, #conditions do
    for key, value in next, conditions[index] do
      recorded[key] = value
    end
  end

  assert(recorded.screen == '1280x720' and recorded.windowsLayer == '1280x720')
  assert(
    recorded.content
      == 'builtin.omwscripts;morrowind.esm;tribunal.esm;bloodmoon.esm;h3-parity.omwscripts'
  )
  assert(recorded.apiRevision == 160)
  assert(recorded.messageTimePerChar == 0.1)
  assert(recorded.settleSeconds == 0.3 and recorded.shotSeconds == 2)

  Parity.stop()
  frames(2)
end

testRefusesUnexpectedContent()
testAllowsTheFileThatStartsARun()
testStartsAtOnceWithNoMenuOpen()
testWaitsForTheConsoleToClose()
testCapturesAModeOverABareBaseline()
testKeepsTheStatusLineOutOfEveryCapture()
testLeavesTheEngineTimeToWriteEachCapture()
testGoesOnWhenAModeDoesNotOpen()
testOpensAWindowOnItsObjectBesideTheWindowsItComesWith()
testOpensADialogueOverABareScreen()
testFailsAWindowWhoseObjectIsNotNear()
testFailsAWindowThatDoesNotOpenOnItsObject()
testShowsAMessageWithTheHud()
testWaitsOutTheMessageBeforeItsReconstruction()
testWatchesTheWorldPauseForAnInteractiveMessage()
testFailsAnInteractiveMessageThatDoesNotOpen()
testTakesAClickAsTheSignThatAWindowIsOpen()
testSaysWhatEachStepWaitsFor()
testOpensADialogOnceAndWaitsForItToClose()
testLeavesAnOpenDialogItsModeWhenStopped()
testSkipsWhatItHasNoWayToCapture()
testGivesBackTheWindowsWhenStopped()
testLeavesTheGameUsableWhenARunFails()
testRecordsTheConditions()

print 'H3UI parity capture tests passed'
