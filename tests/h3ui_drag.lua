---@omw-context none

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_drag%.lua$' or '.'

package.path = root .. '/content/h3lp_yours3lf/?.lua;' .. package.path

local GetMetatable, NewProxy, PCall, SetMetatable, StrFormat, ToString, Type =
  getmetatable, newproxy, pcall, setmetatable, string.format, tostring, type

-- Whether the left button is held, as the engine would answer.
local buttonDown = false

-- Every Element the drag module made, in order.
local icons = {}

package.preload['openmw.async'] = function()
  -- A fresh callback each time, as the engine makes: two slots share one only if they were
  -- given the same one.
  return {
    callback = function(_, fn)
      return function(...) return fn(...) end
    end,
  }
end

package.preload['openmw.input'] = function()
  return { isMouseButtonPressed = function() return buttonDown end }
end

package.preload['openmw.ui'] = function()
  -- Content as the engine gives it: by position, by a child's name, and with add and indexOf.
  local function content(value)
    local function find(key)
      for index = 1, #value do
        local child = value[index]
        if child == key or (Type(child) == 'table' and child.name == key) then return index end
      end
    end

    local methods = {
      add = function(_, child) value[#value + 1] = child end,
      indexOf = function(_, key) return find(key) end,
    }

    local proxy = NewProxy(true)
    local metatable = GetMetatable(proxy)
    metatable.__index = function(_, key)
      if Type(key) == 'number' then return value[key] end
      if methods[key] then return methods[key] end
      local index = find(key)
      return index and value[index] or nil
    end
    metatable.__newindex = function(_, key, child)
      local index = Type(key) == 'number' and key or find(key)
      if child == nil then
        if index then table.remove(value, index) end
      elseif index then
        value[index] = child
      else
        value[#value + 1] = child
      end
    end
    metatable.__len = function() return #value end
    return proxy
  end

  return {
    content = content,
    create = function(layout)
      local icon = { layout = layout, updates = 0, destroyed = false }
      function icon:update() self.updates = self.updates + 1 end
      function icon:destroy() self.destroyed = true end
      icons[#icons + 1] = icon
      return icon
    end,
    layers = { indexOf = function() return 1 end },
    screenSize = function() return { x = 1920, y = 1080 } end,
    texture = function(options) return options end,
    ALIGNMENT = { Start = 'Start', Center = 'Center', End = 'End' },
    TYPE = {
      Flex = 'Flex',
      Image = 'Image',
      Text = 'Text',
      TextEdit = 'TextEdit',
      Widget = 'Widget',
    },
  }
end

package.preload['openmw.util'] = function()
  local Vector = {}
  Vector.__index = Vector
  Vector.__sub = function(a, b) return SetMetatable({ x = a.x - b.x, y = a.y - b.y }, Vector) end
  function Vector:length() return math.sqrt(self.x * self.x + self.y * self.y) end

  return {
    clamp = function(value, low, high)
      if value < low then return low end
      if value > high then return high end
      return value
    end,
    color = {
      rgb = function(r, g, b) return { r = r, g = g, b = b } end,
      rgba = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end,
    },
    vector2 = function(x, y) return SetMetatable({ x = x, y = y }, Vector) end,
  }
end

package.preload['scripts.h3.ui.appearance'] = function()
  return {
    chrome = function(path) return path end,
    token = function(path) return path end,
  }
end

-- A frame or surface without its art: the widget, its events and whatever it holds.
local function plainFrame(options)
  local ui = require 'openmw.ui'
  return {
    type = 'Widget',
    name = options.name,
    props = options.props,
    external = options.external,
    events = options.events,
    userData = options.userData,
    content = ui.content(options.content or {}),
  }
end

package.preload['scripts.h3.ui.surface'] = function() return { build = plainFrame } end

package.preload['scripts.h3.ui.chrome'] = function()
  return {
    frame = plainFrame,
    texture = function(value) return { art = value } end,
  }
end

local adapters = require 'scripts.h3.ui.components'
local drag = require 'scripts.h3.components.drag'
local newFocusManager = require 'scripts.h3.ui.focusManager'
local newRegistry = require 'scripts.h3.ui.registry'
local util = require 'openmw.util'

local Vector2 = util.vector2

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, ToString(expected), ToString(actual)), 2)
  end
end

-- One scope's worth of slots: its own registry, and a log of what the application was told.
local function newScope()
  local scope = { log = {} }
  local registry = newRegistry(adapters)
  scope.registry = registry

  local function note(...) scope.log[#scope.log + 1] = table.concat({ ... }, ' ') end

  function scope.build(name, args)
    return registry.build(name, args, {}, nil, nil, function() end)
  end

  ---A slot that reports everything. `extra` overrides or removes: false removes a callback.
  function scope.slot(name, extra)
    local args = {
      name = name,
      userData = { id = name },
      resource = { path = name },
      draggable = true,
      onActivate = function() note('activate', name) end,
      onDragStart = function(source) note('start', source.name) end,
      onDrop = function(source, target) note('drop', source.name, target.name) end,
      onDragEnd = function(source, target)
        note('end', source.name, target and target.name or 'none')
      end,
    }
    if extra then
      for key, value in next, extra do
        if value == false and key ~= 'acceptsDrop' and key ~= 'draggable' then
          args[key] = nil
        else
          args[key] = value
        end
      end
    end
    return scope.build('itemSlot', args), args
  end

  function scope.told() return table.concat(scope.log, ', ') end

  return scope
end

-- The pointer, as the engine reports it to the widgets.
local function press(slot, x, y, button)
  buttonDown = true
  if slot.events.mousePress then
    slot.events.mousePress({ button = button or 1, position = Vector2(x, y) }, slot)
  end
end

local function move(slot, x, y)
  if slot.events and slot.events.mouseMove then
    slot.events.mouseMove({ position = Vector2(x, y) }, slot)
  end
end

---Let go. While the button was down every event went to `slot`; now the engine gives the
---pointer to whatever is under it, in the same step. `over` is that widget, or nil for none.
local function release(slot, x, y, over, button)
  buttonDown = false
  local event = { button = button or 1, position = Vector2(x, y) }
  if slot.events.mouseRelease then slot.events.mouseRelease(event, slot) end

  if over == slot then
    if slot.events.mouseClick then slot.events.mouseClick(event, slot) end
    return
  end

  if slot.events.focusLoss then slot.events.focusLoss(nil, slot) end
  if over and over.events then
    move(over, x, y)
    if over.events.focusGain then over.events.focusGain(nil, over) end
  end
end

local function frame() drag.flush() end

local function testAnAcceptedDrop()
  local scope = newScope()
  local source, target = scope.slot 'sword', scope.slot('chest', { resource = false })
  local made = #icons

  press(source, 100, 100)
  move(source, 102, 101)
  assertEqual(scope.told(), '', 'a press that barely moved is not a drag')
  assertEqual(drag.isActive(), false, 'and nothing is being dragged')

  move(source, 104, 100)
  assertEqual(scope.told(), 'start sword', 'four pixels of travel start one')
  assertEqual(drag.isActive(), true, 'and it is in progress')
  assertEqual(#icons, made + 1, 'with one icon')

  local icon = icons[#icons]
  assertEqual(icon.layout.layer, 'Notification', 'on the layer over every window')
  assertEqual(icon.layout.props.resource.path, 'sword', 'showing what is dragged')
  assertEqual(icon.layout.props.position.x, 104, 'under the pointer')

  move(source, 300, 250)
  assertEqual(icon.layout.props.position.x, 300, 'the icon follows the pointer')
  assertEqual(icon.layout.props.position.y, 250, 'both ways')
  assertEqual(icon.updates, 1, 'and is redrawn')
  frame()
  assertEqual(drag.isActive(), true, 'a frame with the button down changes nothing')

  release(source, 300, 250, target)
  assertEqual(scope.told(), 'start sword, drop sword chest, end sword chest', 'the target takes it')
  assertEqual(icon.destroyed, true, 'and the icon is gone')
  assertEqual(drag.isActive(), false, 'and the drag is over')

  frame()
  assertEqual(#scope.log, 3, 'the next frame adds nothing')
end

local function testEndsAreToldByNameAndUserData()
  local scope = newScope()
  local seen = {}
  local source, sourceArgs = scope.slot('ring', {
    onDragStart = function(from) seen.start = from end,
    onDragEnd = function(from, to)
      seen.endFrom, seen.endTo = from, to
    end,
  })
  local target, targetArgs = scope.slot('box', {
    acceptsDrop = function(from, to)
      seen.askFrom, seen.askTo = from, to
      return true
    end,
    onDrop = function(from, to)
      seen.dropFrom, seen.dropTo = from, to
    end,
  })

  press(source, 0, 0)
  move(source, 9, 0)
  release(source, 9, 0, target)

  assertEqual(seen.start.name, 'ring', 'the source is named')
  assertEqual(seen.start.userData, sourceArgs.userData, 'and carries its userData')
  assertEqual(seen.dropTo.name, 'box', 'the target is named')
  assertEqual(seen.dropTo.userData, targetArgs.userData, 'and carries its own')
  assertEqual(seen.askFrom, seen.start, 'acceptsDrop is asked about the same source')
  assertEqual(seen.askTo, seen.dropTo, 'and the same target')
  assertEqual(seen.dropFrom, seen.start, 'onDrop is given the same source')
  assertEqual(seen.endFrom, seen.start, 'and so is onDragEnd')
  assertEqual(seen.endTo, seen.dropTo, 'with the target that took it')
  assert(seen.start ~= source and seen.dropTo ~= target, 'neither is a layout')
end

local function testARefusedDrop()
  local refusals = {
    { 'a slot that says no', { acceptsDrop = false } },
    { 'a rule that returns false', { acceptsDrop = function() return false end } },
    { 'a rule that returns nothing', { acceptsDrop = function() end } },
    { 'a slot with no onDrop', { onDrop = false } },
    { 'a slot with no onDrop that says yes', { onDrop = false, acceptsDrop = true } },
  }

  for index = 1, #refusals do
    local what, extra = refusals[index][1], refusals[index][2]
    local scope = newScope()
    local source, target = scope.slot 'sword', scope.slot('chest', extra)

    press(source, 0, 0)
    move(source, 10, 0)
    local icon = icons[#icons]
    release(source, 50, 50, target)
    frame()

    assertEqual(scope.told(), 'start sword, end sword none', what)
    assertEqual(icon.destroyed, true, what)
    assertEqual(drag.isActive(), false, what)
  end

  local scope = newScope()
  local source = scope.slot 'sword'
  local target = scope.slot('chest', { acceptsDrop = true })
  press(source, 0, 0)
  move(source, 10, 0)
  release(source, 50, 50, target)
  assertEqual(
    scope.told(),
    'start sword, drop sword chest, end sword chest',
    'a slot that says yes'
  )
end

local function testADropOnTheSource()
  local scope = newScope()
  local source = scope.slot 'sword'

  press(source, 0, 0)
  move(source, 30, 0)
  move(source, 2, 1)
  release(source, 2, 1, source)
  assertEqual(scope.told(), 'start sword', 'letting go over the source is not a click')

  frame()
  assertEqual(scope.told(), 'start sword, end sword none', 'and ends the drag with no target')
  assertEqual(icons[#icons].destroyed, true, 'and no icon')

  -- A click that was never a drag still activates.
  press(source, 0, 0)
  release(source, 0, 0, source)
  frame()
  assertEqual(
    scope.told(),
    'start sword, end sword none, activate sword',
    'a plain click activates'
  )

  press(source, 0, 0)
  move(source, 1, 1)
  release(source, 1, 1, source)
  frame()
  assertEqual(#scope.log, 4, 'and so does one with an unsteady hand')
  assertEqual(scope.log[4], 'activate sword', 'as a click')

  -- The pointer wandering over the slot afterwards, button up, drags nothing.
  press(source, 0, 0)
  release(source, 0, 0, source)
  move(source, 30, 0)
  assertEqual(drag.isActive(), false, 'a press that was let go starts nothing later')
  frame()
  assertEqual(#scope.log, 5, 'and only the click was heard')
end

local function testADropOutsideAnySlot()
  local scope = newScope()
  local source = scope.slot 'sword'
  local label = scope.build('text', { text = 'not a slot' })

  press(source, 0, 0)
  move(source, 10, 0)
  release(source, 900, 900, nil)
  assertEqual(scope.told(), 'start sword', 'nothing answers a drop on nothing')
  -- Even if the button is down again by then.
  buttonDown = true
  frame()
  buttonDown = false
  assertEqual(scope.told(), 'start sword, end sword none', 'so the next frame ends the drag')

  press(source, 0, 0)
  move(source, 10, 0)
  release(source, 50, 50, label)
  frame()
  assertEqual(#scope.log, 4, 'a drop on another widget ends the same way')
  assertEqual(scope.log[4], 'end sword none', 'with no target')
end

local function testOnlyThePressedSlotStartsADrag()
  local scope = newScope()
  local source, other = scope.slot 'sword', scope.slot 'axe'

  press(source, 0, 0)
  move(other, 40, 0)
  assertEqual(scope.told(), '', 'a move over another slot does not start the pressed one')
  move(source, 40, 0)
  assertEqual(scope.told(), 'start sword', 'a move reported to the pressed slot does')
  drag.cancel()
  buttonDown = false
end

local function testOnDragStartCanRefuse()
  local scope = newScope()
  local made = #icons
  local source = scope.slot('glued', { onDragStart = function() return false end })
  local target = scope.slot 'chest'

  press(source, 0, 0)
  move(source, 10, 0)
  move(source, 20, 0)
  assertEqual(drag.isActive(), false, 'a refused drag does not start')
  assertEqual(#icons, made, 'and shows no icon')

  release(source, 20, 0, target)
  frame()
  assertEqual(scope.told(), '', 'and nobody is told of a drop or an end')
end

local function testOnlyTheLeftButtonDrags()
  local scope = newScope()
  local source, target = scope.slot 'sword', scope.slot 'chest'

  press(source, 0, 0, 3)
  move(source, 40, 0)
  release(source, 40, 0, target, 3)
  frame()
  assertEqual(scope.told(), '', 'the right button drags nothing')

  local fixed = scope.slot('statue', { draggable = false })
  press(fixed, 0, 0)
  move(fixed, 40, 0)
  release(fixed, 40, 0, target)
  frame()
  assertEqual(scope.told(), '', 'and a slot that is not draggable does not drag')

  -- Letting go of another button mid-drag does not drop.
  press(source, 0, 0)
  move(source, 40, 0)
  source.events.mouseRelease({ button = 3, position = Vector2(40, 0) }, source)
  buttonDown = true
  frame()
  assertEqual(drag.isActive(), true, 'another button does not end a drag')
  release(source, 40, 0, target)
  assertEqual(scope.told(), 'start sword, drop sword chest, end sword chest', 'the left one does')
end

local function testADragAcrossTwoScopes()
  local bag, chest = newScope(), newScope()
  local source = bag.slot 'sword'
  local target = chest.slot('shelf', { draggable = false })

  press(source, 0, 0)
  move(source, 10, 0)
  release(source, 500, 500, target)

  assertEqual(
    bag.told(),
    'start sword, end sword shelf',
    'the source scope hears the start and the end'
  )
  assertEqual(chest.told(), 'drop sword shelf', 'and the target scope hears the drop')
end

local function testALostReleaseEndsTheDrag()
  local scope = newScope()
  local source = scope.slot 'sword'

  press(source, 0, 0)
  move(source, 10, 0)
  -- The window closed under the pointer: no release is ever reported.
  buttonDown = false
  frame()
  assertEqual(scope.told(), 'start sword, end sword none', 'a drag whose button is up is over')
  assertEqual(icons[#icons].destroyed, true, 'and its icon is gone')

  -- The same for a press that never became a drag.
  press(source, 0, 0)
  buttonDown = false
  frame()
  move(source, 50, 0)
  assertEqual(#scope.log, 2, 'a press whose button is up starts nothing later')
end

local function testCancelByCall()
  local scope = newScope()
  local source = scope.slot 'sword'

  assertEqual(drag.cancel(), false, 'cancelling nothing says so')

  press(source, 0, 0)
  assertEqual(drag.cancel(), false, 'a press is not a drag yet')
  move(source, 30, 0)
  assertEqual(scope.told(), '', 'and a cancelled press does not become one')

  press(source, 0, 0)
  move(source, 10, 0)
  assertEqual(drag.cancel(), true, 'a drag can be cancelled')
  assertEqual(scope.told(), 'start sword, end sword none', 'and ends with no target')
  buttonDown = false
end

local function testASlotKeepsItsOwnEvents()
  local scope = newScope()
  local heard = {}
  local plainA, plainB = scope.slot 'a', scope.slot 'b'
  assertEqual(plainA.events.mouseMove, plainB.events.mouseMove, 'slots share one callback')

  local source = scope.slot('sword', {
    events = {
      mouseMove = function(event) heard[#heard + 1] = event.position.x end,
    },
  })
  press(source, 0, 0)
  move(source, 10, 0)
  assertEqual(heard[1], 10, 'the application still hears its own event')
  assertEqual(scope.told(), 'start sword', 'and the drag still starts')
  drag.cancel()
  buttonDown = false

  local quiet = scope.build('itemSlot', { name = 'quiet' })
  assert(
    not (quiet.events and quiet.events.mouseMove),
    'a slot that does neither listens to nothing'
  )
end

-- Focus, a surface and intents, over real slots.
local function newCarry(children, onCancel)
  local scope = newScope()
  local manager = newFocusManager(scope.registry)
  local built = children(scope)
  local root = scope.build('row', { children = built })
  local surface = manager.surface(function() return root end, onCancel)
  manager.open(surface)

  local function go(...)
    local used
    local steps = { ... }
    for index = 1, #steps do
      used = manager.intent(surface, steps[index])
    end
    return used
  end

  return scope, go, manager, surface
end

local function testCarryByIntent()
  local scope, go = newCarry(
    function(scope)
      return {
        (scope.slot 'sword'),
        (scope.slot('empty', { draggable = false, resource = false })),
        (scope.slot('locked', { acceptsDrop = false })),
      }
    end
  )
  local made = #icons

  go 'right'
  assertEqual(go 'activate', true, 'Activate on a draggable slot is used')
  assertEqual(scope.told(), 'start sword', 'to pick its contents up')
  assertEqual(#icons, made + 1, 'with an icon')

  local icon = icons[#icons]
  assertEqual(icon.layout.props.relativePosition.y, 1, 'that waits at the foot of the screen')
  assertEqual(icon.layout.props.resource.path, 'sword', 'showing what is carried')

  frame()
  assertEqual(drag.isActive(), true, 'no button is down, and the carry goes on')

  go('right', 'activate')
  assertEqual(
    scope.told(),
    'start sword, drop sword empty, end sword empty',
    'Activate elsewhere places it'
  )
  assertEqual(icon.destroyed, true, 'and the icon is gone')

  assertEqual(go 'activate', true, 'Activate on a slot that is not draggable')
  assertEqual(scope.log[4], 'activate empty', 'activates it when nothing is carried')

  go('left', 'activate', 'right', 'right', 'activate')
  assertEqual(scope.log[5], 'start sword', 'a second carry starts')
  assertEqual(scope.log[6], 'end sword none', 'and a slot that refuses ends it with no target')
  assertEqual(#scope.log, 6, 'and nothing else')
end

local function testCancelPutsACarriedItemBack()
  local cancelled = 0
  local scope, go, manager, surface = newCarry(function(scope)
    return {
      (scope.slot 'sword'),
      scope.build('button', { name = 'close', label = 'close', onActivate = function() end }),
    }
  end, function() cancelled = cancelled + 1 end)

  go('right', 'activate', 'right')
  assertEqual(go 'cancel', true, 'Cancel while carrying is used')
  assertEqual(scope.told(), 'start sword, end sword none', 'to put the item back, from any control')
  assertEqual(cancelled, 0, 'and does not reach the surface')
  assertEqual(icons[#icons].destroyed, true, 'and the icon is gone')

  go 'cancel'
  assertEqual(cancelled, 1, 'Cancel with nothing carried is the surface\'s again')

  go('left', 'activate', 'activate')
  assertEqual(scope.log[3], 'start sword', 'a carry begun again')
  assertEqual(scope.log[4], 'end sword none', 'is put back by Activate on its own slot')
  assertEqual(#scope.log, 4, 'which does not activate it')

  go 'activate'
  manager.close(surface)
  assertEqual(scope.log[6], 'end sword none', 'closing a surface puts a carried item back')
  assertEqual(drag.isActive(), false, 'and nothing is carried')
end

local function testThePointerAndACarryDoNotMix()
  local scope, go, manager, surface = newCarry(
    function(scope) return { (scope.slot 'sword'), (scope.slot 'chest') } end
  )
  -- The first two slots are reached through focus. These two are for the pointer.
  local loose, other = scope.slot 'loose', scope.slot 'other'

  go('right', 'activate')
  press(loose, 0, 0)
  move(loose, 20, 0)
  release(loose, 20, 0, other)
  frame()
  assertEqual(scope.told(), 'start sword', 'the pointer starts no second drag and drops nothing')
  assertEqual(drag.isActive(), true, 'and the carry goes on')

  -- Nor does a click on the very slot the item was picked up from.
  local sword = manager.focused(surface)
  assertEqual(sword.name, 'sword', 'focus is on the source')
  press(sword, 0, 0)
  release(sword, 0, 0, other)
  assertEqual(scope.told(), 'start sword', 'a click on the source drops the carried item nowhere')
  frame()
  assertEqual(drag.isActive(), true, 'and the carry still goes on')

  go 'cancel'
  press(loose, 0, 0)
  move(loose, 20, 0)
  assertEqual(go 'activate', true, 'Activate on a slot while the pointer drags')
  assertEqual(scope.log[#scope.log], 'start loose', 'neither places nor picks up')
  release(loose, 20, 0, other)
  assertEqual(scope.log[#scope.log], 'end loose other', 'and the pointer finishes its drag')
end

local function testCancelAbandonsAPointerDrag()
  local cancelled = 0
  local scope, go = newCarry(
    function(scope) return { (scope.slot 'sword'), (scope.slot 'chest') } end,
    function() cancelled = cancelled + 1 end
  )
  local loose, other = scope.slot 'loose', scope.slot 'other'

  press(loose, 0, 0)
  move(loose, 20, 0)
  local icon = icons[#icons]
  assertEqual(go 'cancel', true, 'Cancel during a pointer drag is used')
  assertEqual(scope.told(), 'start loose, end loose none', 'to abandon it')
  assertEqual(icon.destroyed, true, 'with its icon')
  assertEqual(cancelled, 0, 'and does not reach the surface')

  -- The button is still down. Letting go later drops nothing.
  move(loose, 60, 0)
  release(loose, 60, 0, other)
  frame()
  assertEqual(#scope.log, 2, 'the release that follows drops nothing')
end

local function testNothingKeepsASlotAlive()
  if not PCall(collectgarbage, 'collect') then return end

  local scope = newScope()
  local watch = SetMetatable({}, { __mode = 'k' })
  do
    local source, target = scope.slot 'sword', scope.slot 'chest'
    watch[source], watch[target] = true, true
    press(source, 0, 0)
    move(source, 10, 0)
    release(source, 10, 0, target)
    frame()
  end

  -- A compiled trace holds the tables it was specialised on; see the focus suite.
  if jit then jit.flush() end
  collectgarbage 'collect'
  collectgarbage 'collect'
  assertEqual(next(watch), nil, 'slots that were dragged between are collected')
end

testAnAcceptedDrop()
testEndsAreToldByNameAndUserData()
testARefusedDrop()
testADropOnTheSource()
testADropOutsideAnySlot()
testOnlyThePressedSlotStartsADrag()
testOnDragStartCanRefuse()
testOnlyTheLeftButtonDrags()
testADragAcrossTwoScopes()
testALostReleaseEndsTheDrag()
testCancelByCall()
testASlotKeepsItsOwnEvents()
testCarryByIntent()
testCancelPutsACarriedItemBack()
testThePointerAndACarryDoNotMix()
testCancelAbandonsAPointerDrag()
testNothingKeepsASlotAlive()

print 'H3UI drag tests passed'
