---@omw-context menu|player
---@module 'scripts.h3.input'

local input = require 'openmw.input'
local storage = require 'openmw.storage'

local StrFormat = string.format

local Input = {}

---@type H3UI.Intent
local Intent = {
  Activate = 'H3UI.Activate',
  Cancel = 'H3UI.Cancel',
  Down = 'H3UI.NavigateDown',
  Left = 'H3UI.NavigateLeft',
  Remove = 'H3UI.Remove',
  Right = 'H3UI.NavigateRight',
  Use = 'H3UI.Use',
  Up = 'H3UI.NavigateUp',
}

Input.Intent = Intent

---What the binding page has recorded for a slot.
---@type H3UI.InputBindingStates
local BindingState = {
  Configured = 'configured',
  Cleared = 'cleared',
  Uninitialized = 'uninitialized',
}

Input.BindingState = BindingState

local BindingSection = storage.playerSection 'OMWInputBindings'
local BindingStateSection = storage.playerSection 'H3UIInputBindingState'

---@type table<string, H3UI.FocusIntent>
local FocusIntents = {
  [Intent.Activate] = 'activate',
  [Intent.Cancel] = 'cancel',
  [Intent.Down] = 'down',
  [Intent.Left] = 'left',
  [Intent.Remove] = 'remove',
  [Intent.Right] = 'right',
  [Intent.Use] = 'use',
  [Intent.Up] = 'up',
}

---@type H3UI.InputActionDefinition[]
local ActionDefinitions = {}
local actionsRegistered = false

---@param info openmw.input.ActionInfo
---@param settingKey string
---@param bindings H3UI.InputBindingSlot[]
---@return nil
local function registerAction(info, settingKey, bindings)
  local definition = {
    bindings = bindings,
    info = info,
    settingKey = settingKey,
  }
  ActionDefinitions[#ActionDefinitions + 1] = definition
end

---@param key string
---@param name string
---@param description string
---@param settingKey string
---@param keyboardDefault number
---@param controllerDefault number
---@return nil
local function registerBooleanAction(
  key,
  name,
  description,
  settingKey,
  keyboardDefault,
  controllerDefault
)
  registerAction(
    {
      key = key,
      type = input.ACTION_TYPE.Boolean,
      l10n = 'H3',
      name = name,
      description = description,
      defaultValue = false,
    },
    settingKey,
    {
      {
        id = StrFormat('%s.keyboard', key),
        device = 'keyboard',
        default = keyboardDefault,
      },
      {
        id = StrFormat('%s.mouse', key),
        device = 'mouse',
      },
      {
        id = StrFormat('%s.controller', key),
        device = 'controller',
        default = controllerDefault,
      },
    }
  )
end

registerBooleanAction(
  Intent.Up,
  'H3UIInputNavigateUpName',
  'H3UIInputNavigateUpDescription',
  'navigateUp',
  input.KEY.W,
  input.CONTROLLER_BUTTON.DPadUp
)
registerBooleanAction(
  Intent.Down,
  'H3UIInputNavigateDownName',
  'H3UIInputNavigateDownDescription',
  'navigateDown',
  input.KEY.S,
  input.CONTROLLER_BUTTON.DPadDown
)
registerBooleanAction(
  Intent.Left,
  'H3UIInputNavigateLeftName',
  'H3UIInputNavigateLeftDescription',
  'navigateLeft',
  input.KEY.A,
  input.CONTROLLER_BUTTON.DPadLeft
)
registerBooleanAction(
  Intent.Right,
  'H3UIInputNavigateRightName',
  'H3UIInputNavigateRightDescription',
  'navigateRight',
  input.KEY.D,
  input.CONTROLLER_BUTTON.DPadRight
)
registerBooleanAction(
  Intent.Activate,
  'H3UIInputActivateName',
  'H3UIInputActivateDescription',
  'activate',
  input.KEY.Enter,
  input.CONTROLLER_BUTTON.A
)
registerBooleanAction(
  Intent.Cancel,
  'H3UIInputCancelName',
  'H3UIInputCancelDescription',
  'cancel',
  input.KEY.Backspace,
  input.CONTROLLER_BUTTON.B
)
registerBooleanAction(
  Intent.Use,
  'H3UIInputUseName',
  'H3UIInputUseDescription',
  'use',
  input.KEY.Space,
  input.CONTROLLER_BUTTON.X
)
registerBooleanAction(
  Intent.Remove,
  'H3UIInputRemoveName',
  'H3UIInputRemoveDescription',
  'remove',
  input.KEY.Delete,
  input.CONTROLLER_BUTTON.Y
)

---@return H3UI.InputActionDefinition[]
function Input.getActionDefinitions()
  local definitions = {}

  for index = 1, #ActionDefinitions do
    definitions[index] = ActionDefinitions[index]
  end

  return definitions
end

---The intent a button is bound to, if any. A slot the binding page has never stored falls back to
---its default, so intents work before the page has been opened; a slot the player cleared does not.
---@param device H3UI.InputBindingDevice
---@param button integer
---@return H3UI.FocusIntent?
function Input.intentFor(device, button)
  for index = 1, #ActionDefinitions do
    local definition = ActionDefinitions[index]
    local bindings = definition.bindings

    for slotIndex = 1, #bindings do
      local slot = bindings[slotIndex]
      ---@type H3UI.InputBindingRecord?
      local record = BindingSection:get(slot.id)
      local bound
      if record then
        bound = record.device == device and record.button == button
      else
        bound = slot.device == device
          and slot.default == button
          and BindingStateSection:get(slot.id) ~= BindingState.Cleared
      end

      if bound then return FocusIntents[definition.info.key] end
    end
  end
end

---@return nil
function Input.registerActions()
  if actionsRegistered then return end

  for index = 1, #ActionDefinitions do
    local definition = ActionDefinitions[index]
    if not input.actions[definition.info.key] then input.registerAction(definition.info) end
  end

  actionsRegistered = true
end

return Input
