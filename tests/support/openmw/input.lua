---@omw-context none

---@module 'support.openmw.input'

local userdata = require 'support.openmw.userdata'

local Error, Next, StrFormat = error, next, string.format

-- SDL's scancodes, which are the engine's.
local Keys = {
  A = 4,
  B = 5,
  C = 6,
  D = 7,
  E = 8,
  F = 9,
  G = 10,
  H = 11,
  I = 12,
  J = 13,
  K = 14,
  L = 15,
  M = 16,
  N = 17,
  O = 18,
  P = 19,
  Q = 20,
  R = 21,
  S = 22,
  T = 23,
  U = 24,
  V = 25,
  W = 26,
  X = 27,
  Y = 28,
  Z = 29,
  Enter = 40,
  Escape = 41,
  Backspace = 42,
  Tab = 43,
  Space = 44,
  F1 = 58,
  F2 = 59,
  F3 = 60,
  F4 = 61,
  F5 = 62,
  F6 = 63,
  F7 = 64,
  F8 = 65,
  F9 = 66,
  F10 = 67,
  F11 = 68,
  F12 = 69,
  Insert = 73,
  Delete = 76,
  RightArrow = 79,
  LeftArrow = 80,
  DownArrow = 81,
  UpArrow = 82,
}

local ControllerButtons = {
  A = 0,
  B = 1,
  X = 2,
  Y = 3,
  Back = 4,
  Guide = 5,
  Start = 6,
  LeftStick = 7,
  RightStick = 8,
  LeftShoulder = 9,
  RightShoulder = 10,
  DPadUp = 11,
  DPadDown = 12,
  DPadLeft = 13,
  DPadRight = 14,
}

local KeyNames = {}
for name, code in Next, Keys do
  KeyNames[code] = name
end

---@return table input
---@return { mouse: table<integer, boolean> } pressed What is held down.
local function newInput()
  local pressed, actions = { mouse = {} }, {}

  return userdata.package('openmw.input', {
    ACTION_TYPE = userdata.package(
      'openmw.input.ACTION_TYPE',
      { Boolean = 0, Number = 1, Range = 2 }
    ),
    CONTROLLER_BUTTON = userdata.package('openmw.input.CONTROLLER_BUTTON', ControllerButtons),
    KEY = userdata.package('openmw.input.KEY', Keys),
    actions = actions,
    getKeyName = function(code) return KeyNames[code] or '' end,
    isMouseButtonPressed = function(button) return pressed.mouse[button] == true end,
    registerAction = function(info)
      if actions[info.key] then
        Error(StrFormat('an action named %s was registered already', info.key), 2)
      end
      actions[info.key] = info
    end,
  }),
    pressed
end

return newInput
