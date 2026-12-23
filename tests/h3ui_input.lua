---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_input%.lua$' or '.'

package.path = StrFormat('%s/content/h3lp_yours3lf/?.lua;%s', root, package.path)

local events = {}

local function record(event) events[#events + 1] = event end

local KEY = {
  A = 4,
  Backspace = 42,
  D = 7,
  Delete = 76,
  Enter = 40,
  Escape = 41,
  S = 22,
  Space = 44,
  W = 26,
  X = 27,
}
local KeyNames =
  { [4] = 'A', [7] = 'D', [22] = 'S', [26] = 'W', [27] = 'X', [40] = 'Enter', [41] = 'Escape' }

local CONTROLLER_BUTTON = {
  A = 0,
  B = 1,
  Back = 4,
  DPadDown = 12,
  DPadLeft = 13,
  DPadRight = 14,
  DPadUp = 11,
  Guide = 5,
  LeftShoulder = 9,
  LeftStick = 7,
  RightShoulder = 10,
  RightStick = 8,
  Start = 6,
  X = 2,
  Y = 3,
}

local actions = {}
local registeredActions = {}

local Input = {
  ACTION_TYPE = { Boolean = 0 },
  CONTROLLER_BUTTON = CONTROLLER_BUTTON,
  KEY = KEY,
  actions = actions,
  getKeyName = function(code) return KeyNames[code] or '' end,
  registerAction = function(info)
    record 'registerAction'
    registeredActions[#registeredActions + 1] = info
    actions[info.key] = info
  end,
}

local sections = {}
local writes = 0

-- One section per name, as in the engine: every script that asks for it reads the same values.
local function storageSection(name)
  if sections[name] then return sections[name] end

  local values = {}
  local section = {
    values = values,
    get = function(_, key) return values[key] end,
    set = function(_, key, value)
      writes = writes + 1
      values[key] = value
    end,
  }
  sections[name] = section
  return section
end

local settingsPages = {}

package.preload['openmw.core'] = function()
  return {
    l10n = function()
      return function(key) return key end
    end,
  }
end
package.preload['openmw.input'] = function() return Input end
package.preload['openmw.storage'] = function() return { playerSection = storageSection } end
package.preload['openmw.ui'] = function()
  return {
    ALIGNMENT = { Center = 'Center' },
    create = function(layout)
      local element = { layout = layout }
      element.update = function() end
      return element
    end,
    registerSettingsPage = function(options) settingsPages[#settingsPages + 1] = options end,
    removeSettingsPage = function(options)
      for index = #settingsPages, 1, -1 do
        if settingsPages[index] == options then table.remove(settingsPages, index) end
      end
    end,
  }
end
package.preload['openmw.util'] = function()
  return { vector2 = function(x, y) return { x = x, y = y } end }
end

local function component(kind)
  return function(options)
    record 'layout'
    options.kind = kind
    return options
  end
end

package.preload['openmw.async'] = function()
  return { callback = function(_, fn) return fn end }
end

-- The page's surface, as the focus manager would keep it.
local PageSurface = { open = false, refreshes = 0 }

package.preload['scripts.h3.ui'] = function()
  return {
    scope = function(options)
      PageSurface.element = options.element
      -- The page's controls come from its own scope: one made elsewhere would redraw nothing
      -- when its look changes.
      return {
        button = component 'button',
        column = component 'column',
        row = component 'row',
        text = component 'text',
        surface = function()
          PageSurface.open = true
          return {
            close = function() PageSurface.open = false end,
            isOpen = function() return PageSurface.open end,
            open = function() PageSurface.open = true end,
            refresh = function() PageSurface.refreshes = PageSurface.refreshes + 1 end,
          }
        end,
      }
    end,
  }
end

local H3Input = require 'scripts.h3.input'
local InputPage = require 'scripts.h3.inputPage'

local Bindings = sections.OMWInputBindings
local BindingStates = sections.H3UIInputBindingState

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
  local writesBefore = writes

  InputPage.onKeyPress(keyPress(KEY.X))
  InputPage.onMouseButtonPress(1)
  InputPage.onControllerButtonPress(CONTROLLER_BUTTON.X)
  InputPage.bindInputButton('keyboard', KEY.X)

  assert(writes == writesBefore)
end

local function testRegisterActionsBeforePage()
  actions[Intent.Cancel] = { key = Intent.Cancel }
  InputPage.register()

  assert(#settingsPages == 1)
  assert(settingsPages[1].name == 'H3UIInputPageName')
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
  assert(#settingsPages == 1)
  assert(#registeredActions == #ExpectedDefinitions - 1)
end

local function testDefaultsInitialised()
  local definitions = H3Input.getActionDefinitions()

  for index = 1, #definitions do
    for slotIndex = 1, #Devices do
      local slot = definitions[index].bindings[slotIndex]
      local binding = Bindings.values[slot.id]

      if slot.default == nil then
        assert(binding == nil)
        assert(BindingStates.values[slot.id] == nil)
      else
        assertEngineRecord(binding, slot.device, slot.default, definitions[index].info.key)
        assert(BindingStates.values[slot.id] == 'configured')
      end
    end
  end
end

local function slotControls(definitionIndex, slotIndex)
  local page = settingsPages[1].element.layout
  local bindingRow = page.children[3 + definitionIndex]
  local slot = bindingRow.children[1 + slotIndex]
  local slotActions = slot[2].children

  return {
    clear = slotActions[1],
    default = slotActions[2],
    label = slot[1].label,
    record = slot[1],
  }
end

local function testColumnsAlign()
  local page = settingsPages[1].element.layout
  local headings = page.children[3]

  for index = 3, #page.children do
    local row = page.children[index]
    assert(row.kind == 'row')
    assert(row.props.size.x == page.props.size.x)
    assert(row.children[1].external.grow == 1)

    for slotIndex = 2, #row.children do
      local column = row.children[slotIndex]
      assert(column.kind == 'column')
      assert(column.props.arrange == 'Center')
      assert(column.props.size.x == headings.children[slotIndex].props.size.x)
    end
  end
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
  assertEngineRecord(Bindings.values['H3UI.Activate.mouse'], 'mouse', 3, Intent.Activate)
  assert(BindingStates.values['H3UI.Activate.mouse'] == 'configured')
  assert(slotControls(5, 2).label == 'Right')

  activate(slotControls(1, 3).record)
  InputPage.onControllerButtonPress(CONTROLLER_BUTTON.Y)
  assertEngineRecord(
    Bindings.values['H3UI.NavigateUp.controller'],
    'controller',
    CONTROLLER_BUTTON.Y,
    Intent.Up
  )
  assert(slotControls(1, 3).label == 'Y')
  assert(slotControls(2, 3).label == 'D-pad Down')

  activate(slotControls(2, 1).record)
  InputPage.onKeyPress(keyPress(KEY.X))
  assertEngineRecord(Bindings.values['H3UI.NavigateDown.keyboard'], 'keyboard', KEY.X, Intent.Down)
  assert(slotControls(2, 1).label == 'X')
end

local function testBackspaceAndBackCancelRecording()
  local writesBefore = writes

  activate(slotControls(3, 1).record)
  InputPage.onKeyPress(keyPress(KEY.Backspace))

  assert(writes == writesBefore)
  assertEngineRecord(Bindings.values['H3UI.NavigateLeft.keyboard'], 'keyboard', KEY.A, Intent.Left)
  assert(slotControls(3, 1).label == 'A')

  activate(slotControls(3, 3).record)
  InputPage.onControllerButtonPress(CONTROLLER_BUTTON.Back)

  assert(writes == writesBefore)
  assertEngineRecord(
    Bindings.values['H3UI.NavigateLeft.controller'],
    'controller',
    CONTROLLER_BUTTON.DPadLeft,
    Intent.Left
  )
  assert(slotControls(3, 3).label ~= 'input_binding_listening')

  InputPage.onKeyPress(keyPress(KEY.X))
  InputPage.onControllerButtonPress(CONTROLLER_BUTTON.X)
  assert(writes == writesBefore)
end

local function testEscapeCancelsRecording()
  local writesBefore = writes

  activate(slotControls(3, 1).record)
  InputPage.onKeyPress(keyPress(KEY.Escape))

  assert(writes == writesBefore)
  assertEngineRecord(Bindings.values['H3UI.NavigateLeft.keyboard'], 'keyboard', KEY.A, Intent.Left)
  assert(slotControls(3, 1).label == 'A')
end

local function testClearAndRestoreDefault()
  local controls = slotControls(4, 1)
  assert(controls.default)
  activate(controls.clear)

  assert(Bindings.values['H3UI.NavigateRight.keyboard'] == nil)
  assert(BindingStates.values['H3UI.NavigateRight.keyboard'] == 'cleared')
  assert(slotControls(4, 1).label == 'None')

  activate(slotControls(4, 1).default)
  assertEngineRecord(
    Bindings.values['H3UI.NavigateRight.keyboard'],
    'keyboard',
    KEY.D,
    Intent.Right
  )
  assert(BindingStates.values['H3UI.NavigateRight.keyboard'] == 'configured')

  local mouse = slotControls(4, 2)
  assert(mouse.clear and mouse.default == nil)
end

-- Runs before the page exists: nothing is stored, so each slot answers with its default.
local function testIntentsBeforeThePageUseDefaults()
  assert(next(Bindings.values) == nil, 'this test must run before the page stores defaults')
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
  local controller = Bindings.values['H3UI.NavigateRight.controller']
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
  activate(slotControls(4, 1).default)
  assert(H3Input.intentFor('mouse', 5) == nil)
  assert(H3Input.intentFor('keyboard', KEY.D) == 'right')
  assert(H3Input.intentFor('keyboard', UnusedKey) == nil)
end

-- The engine does not say when a settings page is on screen. The pointer resting on the page
-- proves it is, so the page takes intents exactly while one of its widgets has the pointer.
local function testThePageTakesIntentsOnlyUnderThePointer()
  local page = settingsPages[1].element.layout
  assert(PageSurface.element() == settingsPages[1].element, 'the surface is the page Element')
  assert(not PageSurface.open, 'a page nobody is pointing at takes no intents')

  page.events.focusGain()
  assert(PageSurface.open, 'the pointer on the page opens it')
  page.events.focusLoss()
  assert(not PageSurface.open, 'and the pointer leaving closes it')

  -- A button takes the pointer from the page around it, so each one reports it too.
  for definitionIndex = 1, 6 do
    for slotIndex = 1, 3 do
      local controls = slotControls(definitionIndex, slotIndex)
      for _, control in next, { controls.record, controls.clear, controls.default } do
        control.events.focusGain()
        assert(PageSurface.open, 'the pointer on a button keeps the page open')
        control.events.focusLoss()
        assert(not PageSurface.open)
      end
    end
  end

  -- Clearing a binding rebuilds every control; the surface is told to find its focus again.
  local refreshes = PageSurface.refreshes
  activate(slotControls(3, 1).clear)
  assert(PageSurface.refreshes == refreshes + 1, 'a rebuilt page keeps its focus')
  activate(slotControls(3, 1).default)
  assert(
    settingsPages[1].element.layout.events.focusLoss,
    'the rebuilt page still watches the pointer'
  )
  assert(slotControls(3, 1).record.events.focusGain, 'and so do its rebuilt buttons')
end

-- Runs last: it replaces the page the other tests look at.
local function testAChangeOfGameStateRebuildsThePage()
  local options = settingsPages[1]
  local old = options.element
  local destroyed = false
  old.destroy = function() destroyed = true end
  local refreshes = PageSurface.refreshes

  InputPage.onStateChanged()
  assert(destroyed, 'the old Element is destroyed')
  assert(#settingsPages == 1, 'one page is registered')
  assert(settingsPages[1] ~= options, 'under fresh options')
  assert(settingsPages[1].element ~= old, 'with a fresh Element')
  assert(settingsPages[1].name == 'H3UIInputPageName')
  assert(slotControls(1, 1).record, 'that holds the bindings')
  assert(PageSurface.element() == settingsPages[1].element, 'the surface follows the new Element')
  assert(PageSurface.refreshes == refreshes + 1, 'and looks for its focus again')
  assert(not PageSurface.open, 'a rebuilt page waits for the pointer again')
end

local function testSecondRecordingCannotStart()
  activate(slotControls(6, 1).record)
  activate(slotControls(6, 3).record)

  assert(slotControls(6, 1).label == 'input_binding_listening')
  assert(slotControls(6, 3).label ~= 'input_binding_listening')

  InputPage.onControllerButtonPress(CONTROLLER_BUTTON.X)
  assertEngineRecord(
    Bindings.values['H3UI.Cancel.keyboard'],
    'controller',
    CONTROLLER_BUTTON.X,
    Intent.Cancel
  )
  assert(slotControls(6, 1).label == 'input_binding_controller X')
  assertEngineRecord(
    Bindings.values['H3UI.Cancel.controller'],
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
testThePageTakesIntentsOnlyUnderThePointer()
testSecondRecordingCannotStart()
testAChangeOfGameStateRebuildsThePage()

print 'H3UI input tests passed'
