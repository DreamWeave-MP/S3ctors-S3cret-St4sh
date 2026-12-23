---@module 'doc.s3maphoreTypes'
---@omw-context player

---The keys and buttons that open the playlist window, go back a song and skip one. S3maphore's settings page
---binds them, and OpenMW pulls the triggers.

local async = require 'openmw.async'
local input = require 'openmw.input'
local storage = require 'openmw.storage'

local Bindings = require 'scripts.s3.music.keyBindings'
local Text = require 'scripts.s3.music.text'

local BindingSection = storage.playerSection 'OMWInputBindings'

local ControllerButtons = {}
for name, button in
  next,
  {
    A = input.CONTROLLER_BUTTON.A,
    B = input.CONTROLLER_BUTTON.B,
    X = input.CONTROLLER_BUTTON.X,
    Y = input.CONTROLLER_BUTTON.Y,
    Back = input.CONTROLLER_BUTTON.Back,
    Guide = input.CONTROLLER_BUTTON.Guide,
    Start = input.CONTROLLER_BUTTON.Start,
    [Text 'ButtonLeftStick'] = input.CONTROLLER_BUTTON.LeftStick,
    [Text 'ButtonRightStick'] = input.CONTROLLER_BUTTON.RightStick,
    LB = input.CONTROLLER_BUTTON.LeftShoulder,
    RB = input.CONTROLLER_BUTTON.RightShoulder,
    [Text 'ButtonPadUp'] = input.CONTROLLER_BUTTON.DPadUp,
    [Text 'ButtonPadDown'] = input.CONTROLLER_BUTTON.DPadDown,
    [Text 'ButtonPadLeft'] = input.CONTROLLER_BUTTON.DPadLeft,
    [Text 'ButtonPadRight'] = input.CONTROLLER_BUTTON.DPadRight,
  }
do
  ControllerButtons[button] = name
end

local Keys = { Open = Bindings.Open, Previous = Bindings.Previous, Skip = Bindings.Skip }

---What a slot is bound to, if it is bound to anything.
---@param slot S3maphoreKeySlot
---@return H3UI.InputBindingRecord?
local function recordOf(slot)
  local record = BindingSection:get(slot.id)
  return record and record.device and record.button and record or nil
end

---What to call the key that pulls a trigger: "F6", or the button if there is no key.
---@param trigger S3maphoreKeyTrigger
---@return string?
function Keys.label(trigger)
  for index = 1, #trigger.slots do
    local record = recordOf(trigger.slots[index])
    if record then
      if record.device == 'keyboard' then return input.getKeyName(record.button) end
      if record.device == 'controller' then
        return ControllerButtons[record.button] or Text('ButtonNumber', { number = record.button })
      end
      return Text('ButtonMouse', { number = record.button })
    end
  end
end

---Whether a trigger was pulled by a key that types a character, which may be meant for a text field.
---@param trigger S3maphoreKeyTrigger
---@return boolean
function Keys.isTyping(trigger)
  for index = 1, #trigger.slots do
    local record = recordOf(trigger.slots[index])
    if
      record
      and record.device == 'keyboard'
      and input.isKeyPressed(record.button)
      and #input.getKeyName(record.button) == 1
    then
      return true
    end
  end
  return false
end

---@param trigger S3maphoreKeyTrigger
---@param handler fun()
---@return nil
function Keys.on(trigger, handler)
  input.registerTriggerHandler(trigger.key, async:callback(handler))
end

return Keys
