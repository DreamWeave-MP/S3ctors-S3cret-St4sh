---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_input%.lua$' or '.'

package.path =
  StrFormat('%s/content/h3lp_yours3lf/?.lua;%s/tests/?.lua;%s', root, root, package.path)

local events = {}

local function record(event) events[#events + 1] = event end

local standIn = require 'support.openmw.init' {
  core = {
    l10n = function()
      return function(key) return key end
    end,
  },
}

local Input = require 'openmw.input'
local ui = require 'openmw.ui'

local CONTROLLER_BUTTON, KEY, actions = Input.CONTROLLER_BUTTON, Input.KEY, Input.actions

local registeredActions = {}
local registerAction = Input.registerAction
Input.registerAction = function(info)
  record 'registerAction'
  registeredActions[#registeredActions + 1] = info
  registerAction(info)
end

local function component(kind)
  return function(options)
    record 'layout'
    options.kind = kind
    return options
  end
end

-- The page as the settings pages draw it: each field built, and built again when it asks.
local PageEvents = {}
local registered, page = {}, {}

package.preload['scripts.h3.settingsPage.pages'] = function()
  return {
    register = function(options)
      registered[#registered + 1] = options
      local fields = options.groups[1].fields
      for index = 1, #fields do
        local field = fields[index]
        local function draw()
          page[index] = field.build {
            ui = {
              button = component 'button',
              column = component 'column',
              row = component 'row',
              spacer = component 'spacer',
              text = component 'text',
            },
            enabled = true,
            width = field.width,
            height = field.height,
            events = PageEvents,
            redraw = function() page[index].draw() end,
          }
          page[index].draw = draw
        end
        draw()
      end
    end,
  }
end

local H3Input = require 'scripts.h3.input'
local InputPage = require 'scripts.h3.inputPage'

local Bindings = standIn.stored.OMWInputBindings
local BindingStates = standIn.stored.H3UIInputBindingState

local Intent = H3Input.Intent
local Devices = { 'keyboard', 'mouse', 'controller' }

local ExpectedDefinitions = {
  { key = Intent.Up, keyboard = KEY.W, controller = CONTROLLER_BUTTON.DPadUp },
  { key = Intent.Down, keyboard = KEY.S, controller = CONTROLLER_BUTTON.DPadDown },
  { key = Intent.Left, keyboard = KEY.A, controller = CONTROLLER_BUTTON.DPadLeft },
  { key = Intent.Right, keyboard = KEY.D, controller = CONTROLLER_BUTTON.DPadRight },
  { key = Intent.Activate, keyboard = KEY.Enter, controller = CONTROLLER_BUTTON.A },
  { key = Intent.Cancel, keyboard = KEY.Backspace, controller = CONTROLLER_BUTTON.B },
  { key = Intent.Use, keyboard = KEY.Space, controller = CONTROLLER_BUTTON.X },
  { key = Intent.Remove, keyboard = KEY.Delete, controller = CONTROLLER_BUTTON.Y },
}

local function keyPress(code)
  return {
    code = code,
    symbol = '',
    withAlt = false,
    withCtrl = false,
    withShift = false,
    withSuper = false,
  }
end

local function invalidBinding(binding)
  local devices = { keyboard = true, mouse = true, controller = true }

  if not binding.key then
    return 'has no key'
  elseif binding.type ~= 'action' and binding.type ~= 'trigger' then
    return 'has invalid type'
  elseif binding.type == 'action' and not actions[binding.key] then
    return 'action does not exist'
  elseif not binding.device or not devices[binding.device] then
    return 'invalid device'
  elseif not binding.button then
    return 'has no button'
  end
end

local function assertEngineRecord(binding, device, button, key)
  assert(binding, 'expected a binding record')
  assert(invalidBinding(binding) == nil, invalidBinding(binding))
  assert(binding.device == device)
  assert(binding.button == button)
  assert(binding.type == 'action')
  assert(binding.key == key)

  local fields = 0
  for _ in next, binding do
    fields = fields + 1
  end
  assert(fields == 4)
end

local function testDefinitions()
  local definitions = H3Input.getActionDefinitions()
  local slotIds = {}

  assert(Intent.Up == 'H3UI.NavigateUp')
  assert(Intent.Down == 'H3UI.NavigateDown')
  assert(Intent.Left == 'H3UI.NavigateLeft')
  assert(Intent.Right == 'H3UI.NavigateRight')
  assert(Intent.Activate == 'H3UI.Activate')
  assert(Intent.Cancel == 'H3UI.Cancel')
  assert(Intent.Use == 'H3UI.Use')
  assert(Intent.Remove == 'H3UI.Remove')

  assert(#definitions == #ExpectedDefinitions)
  for index = 1, #definitions do
    local definition = definitions[index]
    local expected = ExpectedDefinitions[index]

    assert(definition.info.key == expected.key)
    assert(definition.info.type == Input.ACTION_TYPE.Boolean)
    assert(definition.info.defaultValue == false)
    assert(definition.info.l10n == 'H3')
    assert(#definition.bindings == #Devices)

    for slotIndex = 1, #Devices do
      local slot = definition.bindings[slotIndex]
      assert(slot.device == Devices[slotIndex])
      assert(slot.id == StrFormat('%s.%s', expected.key, slot.device))
      assert(slot.default == expected[slot.device])
      assert(not slotIds[slot.id])
      slotIds[slot.id] = true
    end
  end

  assert(H3Input.getActionDefinitions() ~= definitions)
end

local function testInputOutsideRecordingWritesNothing()
  local writesBefore = #standIn.writes

  InputPage.onKeyPress(keyPress(KEY.X))
  InputPage.onMouseButtonPress(1)
  InputPage.onControllerButtonPress(CONTROLLER_BUTTON.X)
  InputPage.bindInputButton('keyboard', KEY.X)

  assert(#standIn.writes == writesBefore)
end

local function testRegisterActionsBeforePage()
  actions[Intent.Cancel] = { key = Intent.Cancel }
  InputPage.register()

  assert(#registered == 1)
  assert(registered[1].name == 'H3UIInputPageName')
  require('scripts.h3.settingsPage.description').describe(registered[1].groups[1])
  assert(#registeredActions == #ExpectedDefinitions - 1)

  local firstLayout
  local lastRegistration = 0
  for index = 1, #events do
    if events[index] == 'registerAction' then lastRegistration = index end
    if events[index] == 'layout' and not firstLayout then firstLayout = index end
  end
  assert(firstLayout and lastRegistration > 0 and lastRegistration < firstLayout)

  InputPage.register()
  H3Input.registerActions()
  assert(#registered == 1)
  assert(#registeredActions == #ExpectedDefinitions - 1)
end

local function testDefaultsInitialised()
  local definitions = H3Input.getActionDefinitions()

  for index = 1, #definitions do
    for slotIndex = 1, #Devices do
      local slot = definitions[index].bindings[slotIndex]
      local binding = Bindings[slot.id]

      if slot.default == nil then
        assert(binding == nil)
        assert(BindingStates[slot.id] == nil)
      else
        assertEngineRecord(binding, slot.device, slot.default, definitions[index].info.key)
        assert(BindingStates[slot.id] == 'configured')
      end
    end
  end
end

local function slotControls(definitionIndex, slotIndex)
  local slot = page[1 + definitionIndex].children[slotIndex]

  return { clear = slot.children[2], label = slot.children[1].label, record = slot.children[1] }
end

---@param definitionIndex integer
local function restore(definitionIndex) registered[1].groups[1].fields[1 + definitionIndex].reset() end

local function testColumnsAlign()
  local fields = registered[1].groups[1].fields

  for index = 1, #page do
    assert(page[index].kind == 'row')
    assert(fields[index].width == fields[1].width, 'every row has the headings\' width')
    for slotIndex = 1, #page[index].children do
      local column = page[index].children[slotIndex]
      assert(column.kind == 'column')
      assert(column.props.arrange == ui.ALIGNMENT.Center)
      assert(column.props.size.x == page[1].children[slotIndex].props.size.x)
    end
  end
  assert(fields[1].reset == nil, 'the headings have nothing to put back')
end

local function activate(control)
  assert(control.kind == 'button')
  assert(control.onActivate({}, control) == true)
end

local function testRecordingWritesEngineRecord()
  local activateMouse = slotControls(5, 2)
  activate(activateMouse.record)
  assert(slotControls(5, 2).label == 'input_binding_listening')

  InputPage.onMouseButtonPress(3)
  assertEngineRecord(Bindings['H3UI.Activate.mouse'], 'mouse', 3, Intent.Activate)
  assert(BindingStates['H3UI.Activate.mouse'] == 'configured')
  assert(slotControls(5, 2).label == 'Right')

  activate(slotControls(1, 3).record)
  InputPage.onControllerButtonPress(CONTROLLER_BUTTON.Y)
  assertEngineRecord(
    Bindings['H3UI.NavigateUp.controller'],
    'controller',
    CONTROLLER_BUTTON.Y,
    Intent.Up
  )
  assert(slotControls(1, 3).label == 'Y')
  assert(slotControls(2, 3).label == 'D-pad Down')

  activate(slotControls(2, 1).record)
  InputPage.onKeyPress(keyPress(KEY.X))
  assertEngineRecord(Bindings['H3UI.NavigateDown.keyboard'], 'keyboard', KEY.X, Intent.Down)
  assert(slotControls(2, 1).label == 'X')
end

local function testBackspaceAndBackCancelRecording()
  local writesBefore = #standIn.writes

  activate(slotControls(3, 1).record)
  InputPage.onKeyPress(keyPress(KEY.Backspace))

  assert(#standIn.writes == writesBefore)
  assertEngineRecord(Bindings['H3UI.NavigateLeft.keyboard'], 'keyboard', KEY.A, Intent.Left)
  assert(slotControls(3, 1).label == 'A')

  activate(slotControls(3, 3).record)
  InputPage.onControllerButtonPress(CONTROLLER_BUTTON.Back)

  assert(#standIn.writes == writesBefore)
  assertEngineRecord(
    Bindings['H3UI.NavigateLeft.controller'],
    'controller',
    CONTROLLER_BUTTON.DPadLeft,
    Intent.Left
  )
  assert(slotControls(3, 3).label ~= 'input_binding_listening')

  InputPage.onKeyPress(keyPress(KEY.X))
  InputPage.onControllerButtonPress(CONTROLLER_BUTTON.X)
  assert(#standIn.writes == writesBefore)
end

local function testEscapeCancelsRecording()
  local writesBefore = #standIn.writes

  activate(slotControls(3, 1).record)
  InputPage.onKeyPress(keyPress(KEY.Escape))

  assert(#standIn.writes == writesBefore)
  assertEngineRecord(Bindings['H3UI.NavigateLeft.keyboard'], 'keyboard', KEY.A, Intent.Left)
  assert(slotControls(3, 1).label == 'A')
end

local function testClearAndRestoreDefault()
  activate(slotControls(4, 1).clear)

  assert(Bindings['H3UI.NavigateRight.keyboard'] == nil)
  assert(BindingStates['H3UI.NavigateRight.keyboard'] == 'cleared')
  assert(slotControls(4, 1).label == 'None')

  -- The mouse slot has no default: putting the action back empties it.
  activate(slotControls(4, 2).record)
  InputPage.onMouseButtonPress(5)
  local field = registered[1].groups[1].fields[5]
  assert(not field.isDefault(), 'a binding that was changed can be put back')
  restore(4)
  assert(field.isDefault(), 'and then has nothing to put back')
  assertEngineRecord(Bindings['H3UI.NavigateRight.keyboard'], 'keyboard', KEY.D, Intent.Right)
  assert(BindingStates['H3UI.NavigateRight.keyboard'] == 'configured')
  assert(slotControls(4, 1).label == 'D')
  assert(Bindings['H3UI.NavigateRight.mouse'] == nil)
  assert(slotControls(4, 2).label == 'None')
end

local function testTheWholePageIsPutBack()
  activate(slotControls(1, 1).clear)
  activate(slotControls(6, 1).clear)
  activate(slotControls(2, 1).record)
  registered[1].groups[1].reset()

  assert(not InputPage.isRecording(), 'a press being waited for is no longer wanted')
  assert(slotControls(1, 1).label == 'W' and slotControls(2, 1).label == 'S')
  assert(H3Input.intentFor('keyboard', KEY.Backspace) == 'cancel')
end

-- Runs before the page exists: nothing is stored, so each slot answers with its default.
local function testIntentsBeforeThePageUseDefaults()
  assert(next(Bindings) == nil, 'this test must run before the page stores defaults')
  assert(H3Input.intentFor('keyboard', KEY.W) == 'up')
  assert(H3Input.intentFor('keyboard', KEY.S) == 'down')
  assert(H3Input.intentFor('keyboard', KEY.A) == 'left')
  assert(H3Input.intentFor('keyboard', KEY.D) == 'right')
  assert(H3Input.intentFor('keyboard', KEY.Enter) == 'activate')
  assert(H3Input.intentFor('keyboard', KEY.Backspace) == 'cancel')
  assert(H3Input.intentFor('keyboard', KEY.Space) == 'use')
  assert(H3Input.intentFor('keyboard', KEY.Delete) == 'remove')
  assert(H3Input.intentFor('controller', CONTROLLER_BUTTON.DPadUp) == 'up')
  assert(H3Input.intentFor('controller', CONTROLLER_BUTTON.A) == 'activate')
  assert(H3Input.intentFor('controller', CONTROLLER_BUTTON.B) == 'cancel')
  assert(H3Input.intentFor('keyboard', KEY.X) == nil)
  -- The same number on another device is another button.
  assert(H3Input.intentFor('mouse', KEY.W) == nil)
end

-- A key no other test binds.
local UnusedKey = 99

local function testIntentsFollowTheStoredBindings()
  -- A cleared slot is unbound: its default no longer answers.
  activate(slotControls(4, 1).clear)
  assert(H3Input.intentFor('keyboard', KEY.D) == nil)
  -- The other slots of the same intent are untouched, whatever earlier tests stored in them.
  local controller = Bindings['H3UI.NavigateRight.controller']
  assert(H3Input.intentFor(controller.device, controller.button) == 'right')

  -- A recorded button answers and the default it replaced does not.
  activate(slotControls(4, 1).record)
  InputPage.onKeyPress(keyPress(UnusedKey))
  assert(H3Input.intentFor('keyboard', UnusedKey) == 'right')
  -- The same number on a controller is a different button.
  assert(H3Input.intentFor('controller', UnusedKey) == nil)
  assert(H3Input.intentFor('keyboard', KEY.D) == nil)

  -- The mouse slot has no default and answers once something is recorded in it.
  assert(H3Input.intentFor('mouse', 5) == nil)
  activate(slotControls(6, 2).record)
  assert(InputPage.isRecording())
  InputPage.onMouseButtonPress(5)
  assert(not InputPage.isRecording())
  assert(H3Input.intentFor('mouse', 5) == 'cancel')

  activate(slotControls(6, 2).clear)
  restore(4)
  assert(H3Input.intentFor('mouse', 5) == nil)
  assert(H3Input.intentFor('keyboard', KEY.D) == 'right')
  assert(H3Input.intentFor('keyboard', UnusedKey) == nil)
end

-- The page takes intents only while one of its widgets has the pointer, so each says so.
local function testEveryButtonReportsThePointer()
  for definitionIndex = 1, 6 do
    for slotIndex = 1, 3 do
      local controls = slotControls(definitionIndex, slotIndex)
      assert(controls.record.events == PageEvents)
      if controls.record.label == 'None' then
        assert(controls.clear.kind == 'spacer', 'there is nothing to clear')
      else
        assert(controls.clear.events == PageEvents)
      end
    end
  end
end

local function testSecondRecordingCannotStart()
  activate(slotControls(6, 1).record)
  activate(slotControls(6, 3).record)

  assert(slotControls(6, 1).label == 'input_binding_listening')
  assert(slotControls(6, 3).label ~= 'input_binding_listening')

  InputPage.onControllerButtonPress(CONTROLLER_BUTTON.X)
  assertEngineRecord(
    Bindings['H3UI.Cancel.keyboard'],
    'controller',
    CONTROLLER_BUTTON.X,
    Intent.Cancel
  )
  assert(slotControls(6, 1).label == 'input_binding_controller X')
  assertEngineRecord(
    Bindings['H3UI.Cancel.controller'],
    'controller',
    CONTROLLER_BUTTON.B,
    Intent.Cancel
  )
end

testDefinitions()
testIntentsBeforeThePageUseDefaults()
testInputOutsideRecordingWritesNothing()
testRegisterActionsBeforePage()
testDefaultsInitialised()
testColumnsAlign()
testRecordingWritesEngineRecord()
testBackspaceAndBackCancelRecording()
testEscapeCancelsRecording()
testClearAndRestoreDefault()
testIntentsFollowTheStoredBindings()
testTheWholePageIsPutBack()
testEveryButtonReportsThePointer()
testSecondRecordingCannotStart()

print 'H3UI input tests passed'
