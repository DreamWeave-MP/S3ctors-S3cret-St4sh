---@omw-context none

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_provider%.lua$' or '.'

package.path = root .. '/content/h3lp_yours3lf/?.lua;' .. package.path

local builtInInterfaces = { MWUI = {} }
package.preload['openmw.interfaces'] = function() return builtInInterfaces end
package.preload['openmw.storage'] = function()
  return { globalSection = function() end, playerSection = function() end }
end

local H3UI = {}
local settingsLoaded = false
local registerActionsCalls = 0
local registerCalls = 0

-- The binding stub: key 10 is Down, controller button 20 is Activate, mouse button 3 is Cancel.
local Bound =
  { keyboard = { [10] = 'down' }, controller = { [20] = 'activate' }, mouse = { [3] = 'cancel' } }
local Input = {
  registerActions = function() registerActionsCalls = registerActionsCalls + 1 end,
  intentFor = function(device, button) return Bound[device][button] end,
}

local recording = false
local recorded = {}
local uiModes = {}
package.preload['openmw.ui'] = function()
  return { _getUiModeStack = function() return uiModes end }
end

local stateChanges, frames = {}, 0
local SettingsPages = {
  onFrame = function() frames = frames + 1 end,
  onStateChanged = function() stateChanges[#stateChanges + 1] = 'settings' end,
  onViewportResized = function() stateChanges[#stateChanges + 1] = 'resized' end,
  register = function() end,
}

local InputPage = {
  isRecording = function() return recording end,
  onControllerButtonPress = function(button) recorded[#recorded + 1] = button end,
  onKeyPress = function(event) recorded[#recorded + 1] = event.code end,
  onMouseButtonPress = function(button) recorded[#recorded + 1] = button end,
  register = function()
    registerCalls = registerCalls + 1
    Input.registerActions()
  end,
}

-- The real scripts.h3.ui creates the focus manager; this stand-in records what the provider asks.
local frameLog = {}
local delivered = {}
local taken
require('scripts.h3.ui.services').focus = {
  press = function(device, button) return taken == string.format('%s %d', device, button) end,
  deliver = function(intent) delivered[#delivered + 1] = intent end,
  flush = function() frameLog[#frameLog + 1] = 'focus' end,
}

-- A drop nobody took is settled before focus is looked for and before anything is redrawn.
package.preload['scripts.h3.components.drag'] = function()
  return { flush = function() frameLog[#frameLog + 1] = 'drag' end }
end
package.preload['scripts.h3.ui'] = function() return H3UI end
package.preload['scripts.h3.settings'] = function()
  settingsLoaded = true
  return {}
end
package.preload['scripts.h3.input'] = function() return Input end
package.preload['scripts.h3.inputPage'] = function() return InputPage end
package.preload['scripts.h3.settingsPage.pages'] = function() return SettingsPages end
package.preload['openmw.menu'] = function() return {} end

local Provider = require 'scripts.h3.provider'
assert(settingsLoaded)
assert(Provider.interfaceName == 'H3UI')
assert(Provider.interface == H3UI)
assert(type(Provider.engineHandlers.onFrame) == 'function')
Provider.engineHandlers.onViewportResized(1280, 720)
assert(stateChanges[1] == 'resized', 'the settings pages hear of a screen that changed size')
stateChanges = {}
Provider.engineHandlers.onStateChanged()
assert(table.concat(stateChanges, ' ') == 'settings', 'the settings pages hear of game starts')
assert(
  H3UI.registerSettingsPage == SettingsPages.register,
  'a menu script can register a settings page'
)
assert(registerCalls == 1)
assert(registerActionsCalls == 1)

-- The menu script delivers intents only while the main menu is the mode on top.
local handlers = Provider.engineHandlers
uiModes = { 'MainMenu' }
handlers.onKeyPress { code = 10 }
handlers.onControllerButtonPress(20)
handlers.onMouseButtonPress(3)
handlers.onKeyPress { code = 11 }
assert(#delivered == 3, 'bound presses on the main menu are intents, unbound ones are not')
assert(delivered[1] == 'down' and delivered[2] == 'activate' and delivered[3] == 'cancel')
assert(#recorded == 4, 'the binding page still sees every press')

uiModes = {}
handlers.onKeyPress { code = 10 }
uiModes = { 'Interface' }
handlers.onKeyPress { code = 10 }
uiModes = { 'Interface', 'MainMenu' }
assert(#delivered == 3, 'the menu script stays out of play and of the game\'s own modes')

-- A press the binding page is waiting for is bound, not delivered.
recording = true
handlers.onKeyPress { code = 10 }
handlers.onControllerButtonPress(20)
handlers.onMouseButtonPress(3)
assert(#delivered == 3 and #recorded == 9)
recording = false
handlers.onKeyPress { code = 10 }
assert(#delivered == 4)

-- Nor is one that the surface on top keeps for itself.
taken = 'keyboard 10'
handlers.onKeyPress { code = 10 }
assert(#delivered == 4)
taken = nil

-- A text field claims the key it was given, for that frame only.
handlers.onFrame()
require('scripts.h3.ui.services').fieldKey = 10
handlers.onKeyPress { code = 10 }
assert(#delivered == 4, 'a key typed in a field is not an intent')
handlers.onFrame()
handlers.onKeyPress { code = 10 }
assert(#delivered == 5, 'the claim ends with the frame')
assert(frames == 2, 'the settings pages look for a new theme each frame')

frameLog = {}
local updateQueue = require 'scripts.h3.ui.updateQueue'
local updates = 0
local Element = {
  layout = {},
  update = function()
    updates = updates + 1
    frameLog[#frameLog + 1] = 'update'
  end,
}
updateQueue.queue { pending = false, resolveElement = function() return Element end }
Provider.engineHandlers.onFrame()
assert(updates == 1)
-- Focus is found again before the redraw, so the look it restores is in the same frame.
assert(frameLog[1] == 'drag' and frameLog[2] == 'focus' and frameLog[3] == 'update')

package.loaded['scripts.h3.provider'] = nil
package.loaded['scripts.s3.scriptContext'] = nil
package.loaded['openmw.menu'] = nil
package.preload['openmw.menu'] = nil
builtInInterfaces.UI = {}

settingsLoaded = false
registerActionsCalls = 0
registerCalls = 0
Provider = require 'scripts.h3.provider'
assert(not settingsLoaded)
assert(Provider.interface == H3UI)
assert(type(Provider.engineHandlers.onFrame) == 'function')
assert(registerCalls == 0)
assert(registerActionsCalls == 1)

-- The player script delivers in any interface mode but the main menu, and never during play.
handlers = Provider.engineHandlers
delivered = {}
recorded = {}
uiModes = {}
handlers.onKeyPress { code = 10 }
uiModes = { 'Interface', 'MainMenu' }
handlers.onKeyPress { code = 10 }
assert(#delivered == 0)
uiModes = { 'Interface' }
handlers.onKeyPress { code = 10 }
handlers.onControllerButtonPress(20)
handlers.onMouseButtonPress(3)
assert(#delivered == 3 and delivered[2] == 'activate')
assert(#recorded == 0, 'the binding page belongs to the menu script')

print 'H3UI provider tests passed'
