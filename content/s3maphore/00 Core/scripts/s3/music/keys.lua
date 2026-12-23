---@module 'doc.s3maphoreTypes'
---@omw-context player

---The keys and buttons that open the playlist window, go back a song and skip one. The Settings view of
---that window binds them, and OpenMW pulls the triggers.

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
Keys.all = { Keys.Open, Keys.Previous, Keys.Skip }

---What a slot is bound to, if it is bound to anything.
---@param slot S3maphoreKeySlot
---@return H3UI.InputBindingRecord?
local function recordOf(slot)
  local record = BindingSection:get(slot.id)
  return record and record.device and record.button and record or nil
end

---What to call what a slot is bound to: "F6". Nil when that is nothing.
---@param slot S3maphoreKeySlot
---@return string?
function Keys.slotLabel(slot)
  local record = recordOf(slot)
  if not record then return end
  if record.device == 'keyboard' then return input.getKeyName(record.button) end
  if record.device == 'controller' then
    return ControllerButtons[record.button] or Text('ButtonNumber', { number = record.button })
  end
  return Text('ButtonMouse', { number = record.button })
end

---What to call the key that pulls a trigger, or the button if there is no key.
---@param trigger S3maphoreKeyTrigger
---@return string
function Keys.label(trigger)
  for index = 1, #trigger.slots do
    local label = Keys.slotLabel(trigger.slots[index])
    if label then return label end
  end
  return Text 'KeyNone'
end

---Bind a slot, or empty it. One that has a default keeps a record that names no button, so that it
---does not get the default back the next time the game starts.
---@param trigger S3maphoreKeyTrigger
---@param slot S3maphoreKeySlot
---@param device? H3UI.InputBindingDevice
---@param button? integer
---@return nil
function Keys.bind(trigger, slot, device, button)
  local record
  if button or slot.default then
    record = { button = button, device = device, key = trigger.key, type = 'trigger' }
  end
  BindingSection:set(slot.id, record)
end

---Whether a slot can be emptied. The playlist window must keep one, because its keys are set in it.
---@param trigger S3maphoreKeyTrigger
---@param slot S3maphoreKeySlot
---@return boolean
function Keys.canClear(trigger, slot)
  if not recordOf(slot) then return false end
  if trigger ~= Keys.Open then return true end
  for index = 1, #trigger.slots do
    if trigger.slots[index] ~= slot and recordOf(trigger.slots[index]) then return true end
  end
  return false
end

---The trigger that another slot already binds a button to.
---@param slot S3maphoreKeySlot
---@param device H3UI.InputBindingDevice
---@param button integer
---@return S3maphoreKeyTrigger?
function Keys.takenBy(slot, device, button)
  for triggerIndex = 1, #Keys.all do
    local trigger = Keys.all[triggerIndex]
    for index = 1, #trigger.slots do
      local record = recordOf(trigger.slots[index])
      if
        trigger.slots[index] ~= slot
        and record
        and record.device == device
        and record.button == button
      then
        return trigger
      end
    end
  end
end

---@param slot S3maphoreKeySlot
---@return boolean
local function isDefault(slot)
  local record = recordOf(slot)
  if not record then return slot.default == nil end
  return record.device == slot.device and record.button == slot.default
end

---@return boolean
function Keys.areDefault()
  for triggerIndex = 1, #Keys.all do
    local slots = Keys.all[triggerIndex].slots
    for index = 1, #slots do
      if not isDefault(slots[index]) then return false end
    end
  end
  return true
end

---@return nil
function Keys.restore()
  for triggerIndex = 1, #Keys.all do
    local trigger = Keys.all[triggerIndex]
    for index = 1, #trigger.slots do
      local slot = trigger.slots[index]
      Keys.bind(trigger, slot, slot.default and slot.device, slot.default)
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
