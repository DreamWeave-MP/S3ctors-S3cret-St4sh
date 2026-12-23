---@omw-context menu
---@module 'scripts.h3.inputPage'

local core = require 'openmw.core'
local input = require 'openmw.input'
local storage = require 'openmw.storage'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local H3Input = require 'scripts.h3.input'
local SettingsPages = require 'scripts.h3.settingsPage.pages'

local Next, StrFormat = next, string.format

local BindingSection = storage.playerSection 'OMWInputBindings'
local BindingStateSection = storage.playerSection 'H3UIInputBindingState'
local InterfaceL10n, L10n = core.l10n 'Interface', core.l10n 'H3'
local UiAlignment, UtilVector2 = ui.ALIGNMENT, util.vector2

local ColumnGap, ColumnWidth, SlotHeight, HeadingHeight = 8, 112, 62, 20
-- What the page has beside the columns: a name, the button that puts a row back, and its edges.
local BesideColumns = 280
local ColumnSize = UtilVector2(ColumnWidth, 0)
local RecordButtonSize = UtilVector2(ColumnWidth, 28)
-- What the button that clears a binding leaves behind when there is nothing to clear.
local ClearRoom = UtilVector2(1, 24)

local BindingState = H3Input.BindingState

local RecordingCancelKeys = {
  [input.KEY.Backspace] = true,
  [input.KEY.Escape] = true,
}

local MouseButtonNames = {
  [1] = 'Left',
  [2] = 'Middle',
  [3] = 'Right',
  [4] = '4',
  [5] = '5',
}

local ControllerButtonNames = {
  [-1] = 'Invalid',
  [input.CONTROLLER_BUTTON.A] = 'A',
  [input.CONTROLLER_BUTTON.B] = 'B',
  [input.CONTROLLER_BUTTON.X] = 'X',
  [input.CONTROLLER_BUTTON.Y] = 'Y',
  [input.CONTROLLER_BUTTON.Back] = 'Back',
  [input.CONTROLLER_BUTTON.Guide] = 'Guide',
  [input.CONTROLLER_BUTTON.Start] = 'Start',
  [input.CONTROLLER_BUTTON.LeftStick] = 'Left Stick',
  [input.CONTROLLER_BUTTON.RightStick] = 'Right Stick',
  [input.CONTROLLER_BUTTON.LeftShoulder] = 'LB',
  [input.CONTROLLER_BUTTON.RightShoulder] = 'RB',
  [input.CONTROLLER_BUTTON.DPadUp] = 'D-pad Up',
  [input.CONTROLLER_BUTTON.DPadDown] = 'D-pad Down',
  [input.CONTROLLER_BUTTON.DPadLeft] = 'D-pad Left',
  [input.CONTROLLER_BUTTON.DPadRight] = 'D-pad Right',
}

---@type H3UI.InputBindingRecording?
local inputBindingRecording

-- How each action's row is drawn again, by the action's key.
---@type table<string, fun()>
local Redraw = {}

---@return nil
local function refreshPage()
  for _, redraw in Next, Redraw do
    redraw()
  end
end

---@param binding? H3UI.InputBindingRecord
---@param slotDevice H3UI.InputBindingDevice
---@param isRecording boolean
---@return string
local function inputBindingLabel(binding, slotDevice, isRecording)
  if isRecording then return L10n 'input_binding_listening' end
  if not binding or not binding.button then return InterfaceL10n 'None' end

  local buttonName
  if binding.device == 'keyboard' then
    buttonName = input.getKeyName(binding.button)
    if buttonName == '' then buttonName = nil end
  elseif binding.device == 'mouse' then
    buttonName = MouseButtonNames[binding.button]
  elseif binding.device == 'controller' then
    buttonName = ControllerButtonNames[binding.button]
  end
  buttonName = buttonName or InterfaceL10n 'NotAvailableShort'

  if binding.device == slotDevice then return buttonName end

  return StrFormat('%s %s', L10n(StrFormat('input_binding_%s', binding.device)), buttonName)
end

---@param slot H3UI.InputBindingSlot
---@param definition H3UI.InputActionDefinition
---@param button number
---@return H3UI.InputBindingRecord
local function inputBindingRecord(slot, definition, button)
  return {
    device = slot.device,
    button = button,
    type = 'action',
    key = definition.info.key,
  }
end

---@param slot H3UI.InputBindingSlot
---@param definition H3UI.InputActionDefinition
---@return nil
local function initializeInputBinding(slot, definition)
  local state = BindingStateSection:get(slot.id) or BindingState.Uninitialized
  if state == BindingState.Configured or state == BindingState.Cleared then return end

  if BindingSection:get(slot.id) ~= nil then
    BindingStateSection:set(slot.id, BindingState.Configured)
  elseif slot.default ~= nil then
    BindingSection:set(slot.id, inputBindingRecord(slot, definition, slot.default))
    BindingStateSection:set(slot.id, BindingState.Configured)
  end
end

---@param slot H3UI.InputBindingSlot
---@param _ H3UI.InputActionDefinition
---@return nil
local function clearInputBinding(slot, _)
  inputBindingRecording = nil
  BindingSection:set(slot.id, nil)
  BindingStateSection:set(slot.id, BindingState.Cleared)
  refreshPage()
end

---Put every binding of an action back: to its default, or to nothing where it has none.
---@param definition H3UI.InputActionDefinition
---@return nil
local function restoreInputBindings(definition)
  for index = 1, #definition.bindings do
    local slot = definition.bindings[index]
    if slot.default == nil then
      BindingSection:set(slot.id, nil)
      BindingStateSection:set(slot.id, BindingState.Cleared)
    else
      BindingSection:set(slot.id, inputBindingRecord(slot, definition, slot.default))
      BindingStateSection:set(slot.id, BindingState.Configured)
    end
  end
end

---@param slot H3UI.InputBindingSlot
---@param definition H3UI.InputActionDefinition
---@return nil
local function startInputBindingRecording(slot, definition)
  if inputBindingRecording then return end

  inputBindingRecording = {
    argument = {
      bindings = definition.bindings,
      key = definition.info.key,
      type = 'action',
    },
    refresh = refreshPage,
    slot = slot,
  }
  refreshPage()
end

---@param device? H3UI.InputBindingDevice
---@param button number
---@return nil
local function bindInputButton(device, button)
  local recording = inputBindingRecording
  if not recording then return end

  if device == nil then
    inputBindingRecording = nil
    refreshPage()
    return
  end

  BindingSection:set(recording.slot.id, {
    device = device,
    button = button,
    type = recording.argument.type,
    key = recording.argument.key,
  })
  BindingStateSection:set(recording.slot.id, BindingState.Configured)
  inputBindingRecording = nil
  refreshPage()
end

---@param control H3UI.SettingsControl
---@param slot H3UI.InputBindingSlot
---@param definition H3UI.InputActionDefinition
---@return openmw.ui.Layout
local function bindingSlot(control, slot, definition)
  local binding = BindingSection:get(slot.id)
  local isRecording = inputBindingRecording ~= nil and inputBindingRecording.slot.id == slot.id

  return control.ui.column {
    gap = 4,
    props = { size = ColumnSize, arrange = UiAlignment.Center },
    children = {
      control.ui.button {
        name = 'record',
        label = inputBindingLabel(binding, slot.device, isRecording),
        events = control.events,
        props = { size = RecordButtonSize },
        onActivate = function()
          startInputBindingRecording(slot, definition)
          return true
        end,
      },
      not isRecording and binding and binding.button and control.ui.button {
        name = 'clear',
        label = L10n 'input_binding_clear',
        events = control.events,
        onActivate = function()
          clearInputBinding(slot, definition)
          return true
        end,
      } or control.ui.spacer { props = { size = ClearRoom } },
    },
  }
end

---@param slots H3UI.InputBindingSlot[]
---@return number
local function slotsWidth(slots) return #slots * (ColumnWidth + ColumnGap) - ColumnGap end

---The device each column is for, above the actions.
---@param slots H3UI.InputBindingSlot[]
---@return H3UI.SettingsFieldOptions
local function headingField(slots)
  return {
    key = 'devices',
    kind = 'custom',
    name = 'input_binding_action',
    width = slotsWidth(slots),
    height = HeadingHeight,
    build = function(control)
      local columns = {}
      for index = 1, #slots do
        local slot = slots[index]
        columns[index] = control.ui.column {
          props = { size = ColumnSize, arrange = UiAlignment.Center },
          children = {
            control.ui.text {
              text = slot.label or L10n(StrFormat('input_binding_%s', slot.device)),
            },
          },
        }
      end

      return control.ui.row { gap = ColumnGap, children = columns }
    end,
  }
end

---@param definition H3UI.InputActionDefinition
---@return H3UI.SettingsFieldOptions
local function bindingField(definition)
  local info, slots = definition.info, definition.bindings

  return {
    key = info.key,
    kind = 'custom',
    name = info.name,
    description = info.description,
    width = slotsWidth(slots),
    height = SlotHeight,
    isDefault = function()
      for index = 1, #slots do
        local slot = slots[index]
        local binding = BindingSection:get(slot.id)
        if (binding and binding.button) ~= slot.default then return false end
        if binding and binding.device ~= slot.device then return false end
      end

      return true
    end,
    reset = function()
      inputBindingRecording = nil
      restoreInputBindings(definition)
      refreshPage()
    end,
    build = function(control)
      Redraw[info.key] = control.redraw

      local columns = {}
      for index = 1, #slots do
        columns[index] = bindingSlot(control, slots[index], definition)
      end

      return control.ui.row { gap = ColumnGap, children = columns }
    end,
  }
end

local registered = false

---@return nil
local function register()
  if registered then return end
  registered = true

  H3Input.registerActions()

  local definitions = H3Input.getActionDefinitions()
  local fields = { headingField(definitions[1].bindings) }
  for index = 1, #definitions do
    local definition = definitions[index]
    for slotIndex = 1, #definition.bindings do
      initializeInputBinding(definition.bindings[slotIndex], definition)
    end
    fields[#fields + 1] = bindingField(definition)
  end

  SettingsPages.register {
    key = 'H3UIControls',
    l10n = 'H3',
    name = 'H3UIInputPageName',
    searchHints = 'H3 controls input bindings keyboard mouse controller navigation',
    minWidth = slotsWidth(definitions[1].bindings) + BesideColumns,
    groups = {
      -- The engine keeps bindings in a section of its own; nothing is stored in this one.
      {
        key = 'SettingsPlayerH3UIControls',
        l10n = 'H3',
        name = 'H3UIInputPageName',
        description = 'H3UIInputPageDescription',
        fields = fields,
        reset = function()
          inputBindingRecording = nil
          for index = 1, #definitions do
            restoreInputBindings(definitions[index])
          end
          refreshPage()
        end,
      },
    },
  }
end

---@param event openmw.input.KeyboardEvent
---@return nil
local function onKeyPress(event)
  bindInputButton(not RecordingCancelKeys[event.code] and 'keyboard' or nil, event.code)
end

---@param button number
---@return nil
local function onMouseButtonPress(button) bindInputButton('mouse', button) end

---@param button number
---@return nil
local function onControllerButtonPress(button)
  bindInputButton(button ~= input.CONTROLLER_BUTTON.Back and 'controller' or nil, button)
end

---Whether the page is waiting for the button to bind, so the next press is not an intent.
---@return boolean
local function isRecording() return inputBindingRecording ~= nil end

return {
  bindInputButton = bindInputButton,
  isRecording = isRecording,
  onControllerButtonPress = onControllerButtonPress,
  onKeyPress = onKeyPress,
  onMouseButtonPress = onMouseButtonPress,
  register = register,
}
