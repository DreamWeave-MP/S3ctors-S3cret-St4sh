---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_stand_in%.lua$' or '.'

package.path =
  StrFormat('%s/content/h3lp_yours3lf/?.lua;%s/tests/?.lua;%s', root, root, package.path)

local install = require 'support.openmw.init'

local standIn = install { settings = { Section = { key = 'kept' } } }

local Runtime = require 'scripts.h3.runtime'
local async = require 'openmw.async'
local core = require 'openmw.core'
local input = require 'openmw.input'
local storage = require 'openmw.storage'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local Vector2 = util.vector2

local function assertRaises(run, message)
  local ok, problem = pcall(run)
  assert(not ok, StrFormat('did not raise: %s', message))
  assert(tostring(problem):find(message, 1, true), problem)
end

-- What it does not have raises, so that a test cannot pass on something the engine would not do.
local function testUnknownNamesRaise()
  assertRaises(
    function() return ui.createWindow end,
    'the stand-in for openmw.ui has no createWindow'
  )
  assertRaises(function() return util.color.hsv end, 'openmw.util.color has no hsv')
  assertRaises(function() return Vector2(1, 2).z end, 'has no member z')
  assertRaises(function() Vector2(1, 2).x = 3 end, 'cannot be given a x')
  assertRaises(function() return core.getGMST 'sNothing' end, 'no game setting sNothing')
  assertRaises(function() return core.l10n 'Nothing' end, 'no messages for Nothing')
end

local function testEngineTypes()
  local types = Runtime.userdataType
  assert(type(Vector2(1, 2)) == 'userdata')
  assert(Runtime.userdataTypeName(Vector2(1, 2)) == types.Vector2)
  assert(Runtime.userdataTypeName(util.vector4(1, 2, 3, 4)) == types.Vector4)
  assert(Runtime.userdataTypeName(util.color.rgb(1, 1, 1)) == types.Color)
end

-- The engine keeps vectors as 32-bit floats, which shows as soon as one is read back.
local function testVectors()
  assert(Vector2(0.1, 0).x == 0.10000000149011612)
  assert(Vector2(16777217, 0).x == 16777216 and Vector2(16777219, 0).x == 16777220)
  assert(Vector2(-0.1, 0).x == -0.10000000149011612)
  assert(Vector2(1, 2) == Vector2(1, 2) and Vector2(1, 2) ~= Vector2(2, 1))
  assert(Vector2(1, 2) + Vector2(3, 4) == Vector2(4, 6))
  assert(Vector2(1, 2) - Vector2(3, 4) == Vector2(-2, -2) and -Vector2(1, 2) == Vector2(-1, -2))
  assert(Vector2(1, 2) * 2 == Vector2(2, 4) and Vector2(1, 2) * Vector2(3, 4) == 11)
  assert(Vector2(2, 4) / 2 == Vector2(1, 2) and Vector2(3, 4):length() == 5)
  assert(Vector2(3, 4):emul(Vector2(2, 2)) == Vector2(6, 8))
  assertRaises(function() Vector2(1) end, 'expected a number')
end

local function testColors()
  local color = util.color.hex 'caa560'
  assert(color:asHex() == 'caa560' and color.a == 1)
  assert(util.color.commaString '202, 165, 96' == color)
  assert(util.color.rgba(2, -1, 0.5, 0.25) == util.color.rgba(1, 0, 0.5, 0.25))
  assertRaises(function() util.color.hex '#caa560' end, 'Invalid hex color')
end

local function testContent()
  local first, second = { name = 'first' }, { name = 'second' }
  local content = ui.content { first }
  assert(content:add(second) == 2 and #content == 2)
  assert(content.first == first and content[2] == second and content:indexOf 'second' == 2)

  content:insert(1, { name = 'zeroth' })
  assert(content:indexOf 'second' == 3)
  content.first = nil
  assert(#content == 2 and content:indexOf 'second' == 2 and content.first == nil)

  local element = ui.create { name = 'inner' }
  content[1] = element
  assert(content[1] == element)
  assertRaises(function() content[5] = {} end, 'Invalid Content index')
  assertRaises(function() ui.content { 'text' } end, 'Content can only contain tables and Elements')
end

local function testElements()
  local element = ui.create { name = 'one' }
  assert(standIn.ui.elements[#standIn.ui.elements] == element)
  element.layout = { name = 'two' }
  element:update()
  assert(element.layout.name == 'two' and standIn.ui.updates[element] == 1)
  assertRaises(function() element.layout = 3 end, 'cannot be given a layout')

  element:destroy()
  assert(standIn.ui.destroyed[element] and standIn.ui.created[#standIn.ui.created] == element)
  assert(standIn.ui.elements[#standIn.ui.elements] ~= element)
end

local function testStorage()
  local section, heard = storage.playerSection 'Section', {}
  assert(section:get 'key' == 'kept')
  section:subscribe(
    async:callback(function(name, key) heard[#heard + 1] = StrFormat('%s.%s', name, key) end)
  )
  local value = { 1 }
  section:set('list', value)
  value[1] = 2
  section:get('list')[1] = 3
  assert(section:get('list')[1] == 1 and heard[1] == 'Section.list')
  assert(standIn.stored.Section.list[1] == 1)
  assert(standIn.writes[1]:find '^Section%.list=')

  -- As in the engine, a subscriber cannot write to the section it is told about.
  local other = storage.playerSection 'Other'
  other:subscribe(async:callback(function() other:set('again', true) end))
  assertRaises(function() other:set('once', true) end, 'cannot change the section')
end

local function testInput()
  assert(input.KEY.A == 4 and input.KEY.Enter == 40 and input.getKeyName(input.KEY.F7) == 'F7')
  assert(not input.isMouseButtonPressed(1))
  standIn.pressed.mouse[1] = true
  assert(input.isMouseButtonPressed(1))

  input.registerAction { key = 'jump' }
  assert(input.actions.jump.key == 'jump')
  assertRaises(function() input.registerAction { key = 'jump' } end, 'registered already')
end

-- A callback that leads back to itself is let go like any other, as the engine's are.
local function testNothingIsKeptAlive()
  local kept = setmetatable({}, { __mode = 'v' })
  do
    local owner = {}
    owner.callback = async:callback(function() return owner end)
    kept.owner = owner
  end
  collectgarbage()
  collectgarbage()
  assert(kept.owner == nil)
end

local function testTimers()
  local ran = 0
  async:newUnsavableSimulationTimer(0, function()
    ran = ran + 1
    async:newUnsavableSimulationTimer(0, function() ran = ran + 1 end)
  end)
  assert(ran == 0)
  standIn.timers.run()
  assert(ran == 2)
end

testUnknownNamesRaise()
testEngineTypes()
testVectors()
testColors()
testContent()
testElements()
testStorage()
testTimers()
testInput()
testNothingIsKeptAlive()

print 'H3UI stand-in tests passed'
