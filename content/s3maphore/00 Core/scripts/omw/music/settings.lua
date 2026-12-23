---@omw-context menu

---Takes the place of OpenMW's own music settings page. S3maphore's settings are in its playlist
---window: this gives each a value the first time S3maphore is installed, and makes the triggers.

local input = require 'openmw.input'
local storage = require 'openmw.storage'

local KeyBindings = require 'scripts.s3.music.keyBindings'
local SettingList = require 'scripts.s3.music.settingList'

for groupIndex = 1, #SettingList do
  local group = SettingList[groupIndex]
  local section = storage.playerSection(group.section)
  for index = 1, #group.settings do
    local setting = group.settings[index]
    if section:get(setting.key) == nil then section:set(setting.key, setting.default) end
  end
end

local BindingSection = storage.playerSection 'OMWInputBindings'

---@param trigger S3maphoreKeyTrigger
---@param slot S3maphoreKeySlot
---@return nil
local function bindDefault(trigger, slot)
  BindingSection:set(
    slot.id,
    { button = slot.default, device = slot.device, key = trigger.key, type = 'trigger' }
  )
end

---Make a trigger the engine can pull, and bind it the first time S3maphore is installed. A slot the
---player emptied holds a record that names no button, so it stays empty.
---@param trigger S3maphoreKeyTrigger
---@return nil
local function registerTrigger(trigger)
  if not input.triggers[trigger.key] then
    input.registerTrigger {
      key = trigger.key,
      l10n = 'S3maphorePlaylists',
      name = trigger.name,
      description = trigger.help,
    }
  end

  for index = 1, #trigger.slots do
    local slot = trigger.slots[index]
    if slot.default and BindingSection:get(slot.id) == nil then bindDefault(trigger, slot) end
  end
end

for _, trigger in next, KeyBindings do
  registerTrigger(trigger)
end

-- Without a key for the window there would be no way to the settings.
local isBound = false
for index = 1, #KeyBindings.Open.slots do
  local record = BindingSection:get(KeyBindings.Open.slots[index].id)
  isBound = isBound or record ~= nil and record.button ~= nil
end
if not isBound then bindDefault(KeyBindings.Open, KeyBindings.Open.slots[1]) end
