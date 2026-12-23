---@omw-context menu|player

local ScriptContext = require 'scripts.s3.scriptContext'
local CurrentContext = ScriptContext.get()

local ui = require 'openmw.ui'

local H3UI = require 'scripts.h3.ui'
local Input = require 'scripts.h3.input'
local drag = require 'scripts.h3.components.drag'
local services = require 'scripts.h3.ui.services'
local updateQueue = require 'scripts.h3.ui.updateQueue'

local Focus = services.focus --[[@as H3UI.FocusManager]]

local engineHandlers = {
  -- Focus is found again first, so the look it restores joins this frame's redraw.
  onFrame = function()
    services.fieldKey = nil
    drag.flush()
    Focus.flush()
    updateQueue.flush()
  end,
}

local IsMenu = CurrentContext == ScriptContext.Types.Menu

---Whether this script's surfaces are the ones on screen. Menu and player scripts both see every
---button press: the menu script takes them while the main menu is up, the player script in any
---other interface mode, and neither while the game is being played. The options window is not a
---mode of its own: with it open the main menu is still on top.
---@return boolean
local function receiving()
  ---@diagnostic disable-next-line: undefined-field
  local modes = ui._getUiModeStack()
  local top = modes[#modes]
  if IsMenu then return top == 'MainMenu' end
  return top ~= nil and top ~= 'MainMenu'
end

---The engine keeps only printable keys from scripts while a text field has key focus. The field
---claims the rest, so Backspace in one is not also Cancel.
---@param device H3UI.InputBindingDevice
---@param button integer
---@return nil
local function deliver(device, button)
  if not receiving() then return end

  local intent = Input.intentFor(device, button)
  if intent then Focus.deliver(intent) end
end

---@param event openmw.input.KeyboardEvent
---@return nil
local function onKeyPress(event)
  if services.fieldKey == event.code then return end
  deliver('keyboard', event.code)
end

---@param button integer
---@return nil
local function onControllerButtonPress(button) deliver('controller', button) end

---@param button integer
---@return nil
local function onMouseButtonPress(button) deliver('mouse', button) end

if IsMenu then
  ---@omw-context-next menu
  require 'scripts.h3.settings'

  ---@omw-context-next menu
  local InputPage = require 'scripts.h3.inputPage'
  InputPage.register()
  ---@omw-context-next menu
  local SettingsPages = require 'scripts.h3.settingsPage.pages'
  H3UI.registerSettingsPage = SettingsPages.register

  ---@return nil
  engineHandlers.onStateChanged = function()
    InputPage.onStateChanged()
    SettingsPages.onStateChanged()
  end
  engineHandlers.onViewportResized = SettingsPages.onViewportResized

  local flushFrame = engineHandlers.onFrame
  engineHandlers.onFrame = function()
    SettingsPages.onFrame()
    flushFrame()
  end

  ---The binding page takes a press it is waiting for; that press is not also an intent.
  ---@generic T
  ---@param record fun(value: T): nil
  ---@param pass fun(value: T): nil
  ---@return fun(value: T): nil
  local function recordingFirst(record, pass)
    return function(value)
      if InputPage.isRecording() then return record(value) end
      record(value)
      pass(value)
    end
  end

  engineHandlers.onControllerButtonPress =
    recordingFirst(InputPage.onControllerButtonPress, onControllerButtonPress)
  engineHandlers.onKeyPress = recordingFirst(InputPage.onKeyPress, onKeyPress)
  engineHandlers.onMouseButtonPress =
    recordingFirst(InputPage.onMouseButtonPress, onMouseButtonPress)
else
  ---@return nil
  H3UI.registerSettingsPage = function()
    error('H3UI.registerSettingsPage is for menu scripts: only they can add a settings page', 2)
  end

  Input.registerActions()
  engineHandlers.onControllerButtonPress = onControllerButtonPress
  engineHandlers.onKeyPress = onKeyPress
  engineHandlers.onMouseButtonPress = onMouseButtonPress
end

return {
  interfaceName = 'H3UI',
  interface = H3UI,
  engineHandlers = engineHandlers,
}
