---@omw-context none

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_focus%.lua$' or '.'

package.path = root .. '/content/h3lp_yours3lf/?.lua;' .. package.path

local GetMetatable, NewProxy, PCall, StrFind, StrFormat, ToString, Type =
  getmetatable, newproxy, pcall, string.find, string.format, tostring, type

package.preload['openmw.async'] = function()
  return { callback = function(_, fn) return fn end }
end

package.preload['openmw.input'] = function()
  return { isMouseButtonPressed = function() return false end }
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
    vector2 = function(x, y) return { x = x, y = y } end,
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
local intents = require 'scripts.h3.components.intents'
local newFocusManager = require 'scripts.h3.ui.focusManager'
local newRegistry = require 'scripts.h3.ui.registry'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local Vector2 = util.vector2

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, ToString(expected), ToString(actual)), 2)
  end
end

local function assertFails(fn, fragment, message)
  local ok, failure = PCall(fn)
  assert(not ok, StrFormat('%s: did not fail', message))
  assert(StrFind(failure, fragment, 1, true), StrFormat('%s: failed with %s', message, failure))
end

-- A registry over the real components, a focus manager on it, and a record of which layouts
-- have been given the focused state.
local function newWorld()
  local world = { invalidations = 0, lit = {}, log = {} }
  local registry = newRegistry(adapters)
  local setFocused = registry.setFocused
  registry.setFocused = function(layout, focused)
    world.lit[layout] = focused or nil
    return setFocused(layout, focused)
  end

  world.registry = registry
  world.manager = newFocusManager(registry)

  function world.build(name, args)
    return registry.build(
      name,
      args,
      {},
      nil,
      nil,
      function() world.invalidations = world.invalidations + 1 end
    )
  end

  function world.button(name, extra)
    local args = {
      name = name,
      label = name,
      onActivate = function(event) world.log[#world.log + 1] = { name, event } end,
    }
    if extra then
      for key, value in next, extra do
        args[key] = value
      end
    end
    return world.build('button', args)
  end

  function world.row(children, extra)
    local args = { children = children }
    if extra then
      for key, value in next, extra do
        args[key] = value
      end
    end
    return world.build('row', args)
  end

  function world.column(children, extra)
    local args = { children = children }
    if extra then
      for key, value in next, extra do
        args[key] = value
      end
    end
    return world.build('column', args)
  end

  -- A surface over a root that can be swapped, as an Element's layout is on a redraw.
  function world.surface(root, onCancel, onIntent, onPress, onFocus)
    local holder = { root = root }
    local surface = world.manager.surface(
      function() return holder.root end,
      onCancel,
      onIntent,
      onPress,
      onFocus
    )
    world.manager.open(surface)
    return surface, holder
  end

  function world.name(surface)
    local layout = world.manager.focused(surface)
    return layout and layout.name or nil
  end

  function world.go(surface, ...)
    local moved
    local steps = { ... }
    for index = 1, #steps do
      moved = world.manager.intent(surface, steps[index])
    end
    return moved
  end

  function world.litCount()
    local count = 0
    for _ in next, world.lit do
      count = count + 1
    end
    return count
  end

  return world
end

local function names(layouts)
  local result = {}
  for index = 1, #layouts do
    result[index] = layouts[index].name or '?'
  end
  return table.concat(result, ' ')
end

local function order(world, root)
  local focus = require 'scripts.h3.ui.focus'
  local entries = focus.collect(root, world.registry)
  local layouts = {}
  for index = 1, #entries do
    layouts[index] = entries[index].layout
  end
  return names(layouts)
end

-- Something that is not a table and answers .layout, as an Element does.
local function element(layout)
  local proxy = NewProxy(true)
  GetMetatable(proxy).__index = { layout = layout }
  return proxy
end

local function testOrderFollowsDeclaration()
  local world = newWorld()
  local root = world.column {
    world.row { world.button 'a', world.button 'b' },
    world.build('text', { text = 'not a control' }),
    world.button 'c',
    world.button('hidden', { props = { visible = false } }),
    world.column({ world.button 'inside hidden' }, { props = { visible = false } }),
    world.button('disabled', { disabled = true }),
    world.button('opted out', { focusable = false }),
    element(world.column { world.button 'nested' }),
    world.button 'd',
  }

  assertEqual(order(world, root), 'a b c nested d', 'controls in declaration order')
end

local function testACompositeIsOneStop()
  local world = newWorld()
  local selector = world.build('selector', { name = 'selector', items = { 'x', 'y' } })
  local closed = world.build('collapsible', {
    name = 'closed',
    title = 'Closed',
    children = { world.button 'unseen' },
  })
  local open = world.build('collapsible', {
    name = 'open',
    title = 'Open',
    expanded = true,
    children = { world.button 'seen', world.button 'also' },
  })
  local root = world.column { selector, closed, open, world.button 'after' }

  assertEqual(
    order(world, root),
    'selector closed open seen also after',
    'a selector is one stop; a collapsible is one at its header, then its open body'
  )

  local surface = world.surface(root)
  world.manager.focus(surface, open)
  assertEqual(world.go(surface, 'down'), true, 'Down from an open header')
  assertEqual(world.name(surface), 'seen', 'goes into the body')
  world.go(surface, 'down', 'down')
  assertEqual(world.name(surface), 'after', 'and out of the bottom of it')
  world.go(surface, 'up')
  assertEqual(world.name(surface), 'also', 'Up comes back in at the end')
  world.go(surface, 'up', 'up')
  assertEqual(world.name(surface), 'open', 'and up to the header')
end

local function testMovementFollowsRowsAndColumns()
  local world = newWorld()
  local root = world.column {
    world.row { world.button 'a', world.button 'b', world.button 'c' },
    world.button 'd',
    world.row { world.button 'e', world.button 'f' },
  }
  local surface = world.surface(root)
  local function at(name) return assertEqual(world.name(surface), name, 'focus') end

  assertEqual(world.name(surface), nil, 'nothing is focused before the first move')
  assertEqual(world.go(surface, 'down'), true, 'the first move lands')
  at 'a'
  world.go(surface, 'right')
  at 'b'
  world.go(surface, 'right')
  at 'c'
  assertEqual(world.go(surface, 'right'), false, 'focus stops at the end of a row')
  at 'c'
  world.go(surface, 'left', 'left')
  at 'a'
  assertEqual(world.go(surface, 'left'), false, 'and at its start')
  assertEqual(world.go(surface, 'up'), false, 'and at the top of the column')

  world.go(surface, 'right', 'down')
  at 'd'
  assertEqual(world.go(surface, 'right'), false, 'a lone control has nothing beside it')
  world.go(surface, 'down')
  at 'e'
  world.go(surface, 'right')
  at 'f'
  assertEqual(world.go(surface, 'down'), false, 'focus stops at the bottom')
  world.go(surface, 'up')
  at 'd'
  world.go(surface, 'up')
  at 'a'

  assertEqual(world.litCount(), 1, 'exactly one control shows focus')
  assert(world.lit[world.manager.focused(surface)], 'and it is the focused one')
end

local function testFirstMoveStartsAtTheNearEnd()
  local world = newWorld()
  local root = world.column { world.button 'first', world.button 'middle', world.button 'last' }

  local surface = world.surface(root)
  world.go(surface, 'up')
  assertEqual(world.name(surface), 'last', 'Up starts from the end')

  surface = world.surface(root)
  world.go(surface, 'right')
  assertEqual(world.name(surface), 'first', 'Right starts from the beginning')

  local empty = world.surface(world.column { world.build('text', { text = 'nothing here' }) })
  assertEqual(world.go(empty, 'down'), false, 'a surface with no controls takes no focus')
  assertFails(
    function() world.manager.intent(empty, 'sideways') end,
    'intent must be',
    'an unknown intent'
  )
end

local function testRowsOfRowsBehaveAsAGrid()
  local world = newWorld()
  local root = world.column {
    world.row { world.button '1', world.button '2', world.button '3' },
    world.row { world.button '4', world.button '5', world.button '6' },
    world.row { world.button '7', world.button '8' },
  }
  local surface = world.surface(root)
  local function from(name, ...)
    for _, layout in next, { root.content[1], root.content[2], root.content[3] } do
      for index = 1, #layout.content do
        if layout.content[index].name == name then
          world.manager.focus(surface, layout.content[index])
        end
      end
    end
    world.go(surface, ...)
    return world.name(surface)
  end

  assertEqual(from('2', 'down'), '5', 'Down keeps the column')
  assertEqual(from('2', 'down', 'down'), '8', 'through every row')
  assertEqual(from('3', 'down'), '6', 'in the last column too')
  assertEqual(from('3', 'down', 'down'), '8', 'a short row gives its nearest control')
  assertEqual(from('8', 'up', 'up'), '2', 'Up keeps the column as well')
  assertEqual(from('4', 'right', 'right'), '6', 'Left and Right stay in the row')
  assertEqual(from('6', 'right'), '6', 'and stop at its end')
end

local function testWrapIsOptIn()
  local world = newWorld()
  local wrapping = world.row(
    { world.button 'a', world.button 'b', world.button 'c' },
    { focusWrap = true }
  )
  local root = world.column { wrapping, world.button 'below' }
  local surface = world.surface(root)

  world.go(surface, 'down', 'right', 'right')
  assertEqual(world.name(surface), 'c', 'at the end of the row')
  assertEqual(world.go(surface, 'right'), true, 'a wrapping row moves on')
  assertEqual(world.name(surface), 'a', 'to its first control')
  world.go(surface, 'left')
  assertEqual(world.name(surface), 'c', 'and back to its last')
  world.go(surface, 'down')
  assertEqual(world.name(surface), 'below', 'the direction it does not run in still leaves it')
  assertEqual(world.go(surface, 'down'), false, 'the column around it does not wrap')
  assertEqual(order(world, root), 'a b c below', 'a wrapping row is not itself a stop')
end

local function testHandPlacedChildrenStepInDeclarationOrder()
  local world = newWorld()
  local root = {
    type = ui.TYPE.Widget,
    content = ui.content { world.button 'one', world.button 'two', world.button 'three' },
  }
  local surface = world.surface(root)

  world.go(surface, 'down')
  assertEqual(world.name(surface), 'one', 'first')
  world.go(surface, 'right')
  assertEqual(world.name(surface), 'two', 'Right is next')
  world.go(surface, 'down')
  assertEqual(world.name(surface), 'three', 'and so is Down')
  world.go(surface, 'left')
  assertEqual(world.name(surface), 'two', 'Left is previous')
  world.go(surface, 'up')
  assertEqual(world.name(surface), 'one', 'and so is Up')
end

local function testFocusSurvivesReplacedContent()
  local world = newWorld()
  local function build(list)
    local children = {}
    for index = 1, #list do
      children[index] = world.button(list[index])
    end
    return world.column { world.row(children, { name = 'tools' }), world.button 'footer' }
  end

  local surface, holder = world.surface(build { 'a', 'b', 'c' })
  world.go(surface, 'down', 'right')
  assertEqual(world.name(surface), 'b', 'focused')
  local before = world.manager.focused(surface)

  -- The same controls as new layouts, as after any redraw of their scope.
  holder.root = build { 'a', 'b', 'c' }
  world.manager.touch()
  world.manager.flush()
  local after = world.manager.focused(surface)
  assert(after ~= before, 'the layout was replaced')
  assertEqual(after.name, 'b', 'focus is on the control in the same place')
  assert(world.lit[after] and not world.lit[before], 'and the look moved with it')

  -- Reordered: a name is followed, not a position.
  holder.root = build { 'b', 'c', 'a' }
  world.manager.touch()
  world.manager.flush()
  assertEqual(world.name(surface), 'b', 'a named control is followed when the order changes')
  world.go(surface, 'right')
  assertEqual(world.name(surface), 'c', 'and movement uses the new order')

  -- Gone: the nearest control left takes focus on the next move.
  world.manager.focus(surface, holder.root.content[1].content[3])
  assertEqual(world.name(surface), 'a', 'focused the last')
  holder.root = build { 'b', 'c' }
  world.manager.touch()
  world.manager.flush()
  local survivor = world.name(surface)
  assert(
    survivor == 'b' or survivor == 'c',
    'a control that is gone hands focus to one that is left'
  )
  assertEqual(world.litCount(), 1, 'one control shows focus afterwards')

  -- Nothing redrew: flush does not walk anything.
  local walked = false
  holder.root = setmetatable({}, { __index = function() walked = true end })
  world.manager.flush()
  assert(not walked, 'flush is idle when no scope redrew')
end

local function testActivateAndCancel()
  local world = newWorld()
  local toggled, flipped, cancelled = {}, {}, 0
  local root = world.column {
    world.button 'go',
    world.build('toggle', {
      name = 'toggle',
      value = false,
      onChange = function(value) flipped[#flipped + 1] = value end,
    }),
    world.build('collapsible', {
      name = 'more',
      title = 'More',
      onToggle = function(open) toggled[#toggled + 1] = open end,
      children = { world.button 'inner' },
    }),
    world.build('text', { text = 'label' }),
  }
  local surface = world.surface(root, function() cancelled = cancelled + 1 end)

  assertEqual(world.go(surface, 'activate'), false, 'Activate with nothing focused does nothing')
  assertEqual(#world.log, 0, 'and runs nothing')

  world.go(surface, 'down')
  assertEqual(world.go(surface, 'activate'), true, 'Activate on a button')
  assertEqual(#world.log, 1, 'runs onActivate once')
  assertEqual(world.log[1][1], 'go', 'of the focused button')
  assertEqual(world.log[1][2], nil, 'with no event')

  world.go(surface, 'down', 'activate')
  assertEqual(flipped[1], true, 'Activate flips a toggle')
  world.go(surface, 'activate')
  assertEqual(flipped[2], false, 'and flips it back')

  local invalidations = world.invalidations
  world.go(surface, 'down', 'activate')
  assertEqual(toggled[1], true, 'Activate opens a collapsible')
  assert(world.invalidations > invalidations, 'and the scope redraws')
  world.go(surface, 'down')
  assertEqual(world.name(surface), 'inner', 'its body can now be reached')
  world.go(surface, 'up', 'activate')
  assertEqual(toggled[2], false, 'Activate closes it again')

  assertEqual(world.go(surface, 'cancel'), true, 'Cancel reaches the surface')
  assertEqual(cancelled, 1, 'once')
  world.manager.focus(surface, nil)
  world.go(surface, 'cancel')
  assertEqual(cancelled, 2, 'with or without a focused control')

  local plain = world.surface(world.column { world.button 'only' })
  assertEqual(world.go(plain, 'cancel'), false, 'a surface without onCancel leaves Cancel unused')

  -- A control is offered Cancel before the surface.
  local greedy = world.button 'greedy'
  intents.set(greedy, function(intent) return intent == 'cancel' end)
  local guarded = world.surface(world.column { greedy }, function() cancelled = cancelled + 1 end)
  world.go(guarded, 'down', 'cancel')
  assertEqual(cancelled, 2, 'a control that uses Cancel keeps it from the surface')

  -- Use and Remove go the same way, to a handler of their own.
  assertEqual(world.go(plain, 'use'), false, 'a surface without onIntent leaves Use unused')
  local heard, eager = {}, world.button 'eager'
  intents.set(eager, function(intent) return intent == 'use' end)
  local listening = world.surface(world.column { eager }, nil, function(intent)
    heard[#heard + 1] = intent
    return intent == 'remove'
  end)
  assertEqual(world.go(listening, 'use'), false, 'the surface says whether it used one')
  assertEqual(world.go(listening, 'remove'), true, 'and is asked with nothing focused')
  world.go(listening, 'down', 'use')
  assertEqual(#heard, 2, 'a control that uses Use keeps it from the surface')
end

local function testControlsUseTheirOwnIntents()
  local world = newWorld()
  local values, picks, tabsPicked = {}, {}, {}
  local slider = world.build('slider', {
    name = 'slider',
    value = 8,
    min = 0,
    max = 10,
    step = 1,
    onChange = function(value) values[#values + 1] = value end,
  })
  local selector = world.build('selector', {
    name = 'selector',
    items = { 'x', 'y', 'z' },
    onSelect = function(index) picks[#picks + 1] = index end,
  })
  local tabs = world.build('tabs', {
    name = 'tabs',
    items = { 'one', 'two' },
    onSelect = function(index) tabsPicked[#tabsPicked + 1] = index end,
  })
  local root = world.row {
    world.button 'left',
    world.column { slider, selector, tabs },
    world.button 'right',
  }
  local surface = world.surface(root)

  world.manager.focus(surface, slider)
  world.go(surface, 'right', 'right')
  assertEqual(values[#values], 10, 'Right raises a slider by its step')
  assertEqual(world.name(surface), 'slider', 'and focus stays on it')
  assertEqual(world.go(surface, 'right'), true, 'at its maximum Right is passed on')
  assertEqual(world.name(surface), 'right', 'and moves focus')
  assertEqual(#values, 2, 'without another change')
  world.manager.focus(surface, slider)
  world.go(surface, 'left')
  assertEqual(values[#values], 9, 'Left lowers it')

  world.go(surface, 'down')
  assertEqual(world.name(surface), 'selector', 'Down is never taken by a slider')
  world.go(surface, 'right', 'right')
  assertEqual(picks[#picks], 3, 'Right steps a selector forward')
  world.go(surface, 'left')
  assertEqual(picks[#picks], 2, 'Left steps it back')
  world.go(surface, 'left', 'left')
  assertEqual(world.name(surface), 'left', 'at its first item Left moves focus')

  world.manager.focus(surface, tabs)
  local function tabColor(index)
    local label = tabs.content[index]
    while label.content do
      label = label.content[1]
    end
    return label.props.textColor
  end
  assertEqual(tabColor(1), 'color.textPressed', 'tabs show focus on the selected tab')
  world.go(surface, 'right')
  assertEqual(tabsPicked[1], 2, 'Right changes the tab')
  assertEqual(tabColor(2), 'color.textPressed', 'the look follows the selection')
  assert(tabColor(1) ~= 'color.textPressed', 'and leaves the tab that lost it')
  world.go(surface, 'right')
  assertEqual(world.name(surface), 'right', 'at the last tab Right moves focus')
  assert(tabColor(2) ~= 'color.textPressed', 'the look goes when focus does')
end

local function testTheTopSurfaceReceivesIntents()
  local world = newWorld()
  local manager = world.manager
  local base = world.surface(world.column { world.button 'base a', world.button 'base b' })
  manager.deliver 'down'
  manager.deliver 'down'
  assertEqual(world.name(base), 'base b', 'the only surface receives intents')
  local baseFocused = manager.focused(base)

  local dialog = world.surface(world.column { world.button 'ok', world.button 'no' })
  assert(manager.top() == dialog, 'a surface opened later is on top')
  assert(not world.lit[baseFocused], 'the covered surface stops showing focus')
  manager.deliver 'down'
  assertEqual(world.name(dialog), 'ok', 'the top surface receives intents')
  assertEqual(world.name(base), 'base b', 'and the covered one keeps its place')

  local third = world.surface(world.column { world.button 'third' })
  -- Closed out of order: the middle surface goes and the top one stays on top.
  manager.close(dialog)
  assert(manager.top() == third, 'closing a covered surface leaves the top alone')
  assert(not manager.isOpen(dialog) and manager.isOpen(base), 'only that surface left')
  assertEqual(world.litCount(), 0, 'the closed surface shows no focus')

  manager.close(third)
  assert(manager.top() == base, 'closing the top hands intents to the one beneath')
  assert(world.lit[baseFocused], 'which shows focus where it had it')
  manager.deliver 'up'
  assertEqual(world.name(base), 'base a', 'and moves from there')

  -- A surface whose Element is gone is passed over.
  local gone, holder = world.surface(world.column { world.button 'gone' })
  holder.root = nil
  assert(manager.top() == base, 'a surface without a root is skipped')
  assertEqual(manager.deliver 'down', true, 'intents reach the surface beneath it')
  manager.close(gone)

  -- Closing the surface on top takes its focused look with it.
  manager.open(base)
  local held = manager.focused(base)
  assert(held and world.lit[held], 'the top surface shows focus')
  manager.close(base)
  assert(not world.lit[held], 'a closed surface does not')
  manager.close(base)
  assertEqual(manager.top(), nil, 'no surface is left')
  assertEqual(manager.deliver 'down', false, 'and intents go nowhere')
end

local function listOf(world, count, extra)
  local args = {
    name = 'list',
    scroll = true,
    itemHeight = 20,
    itemCount = count,
    props = { size = Vector2(200, 100) },
    renderItem = function(index)
      return world.build('listItem', { name = StrFormat('row %d', index), label = 'row' })
    end,
  }
  if extra then
    for key, value in next, extra do
      args[key] = value
    end
  end
  return world.build('list', args)
end

local function testTheTopSurfaceMayTakeAPress()
  local world = newWorld()
  local taking, seen = false, nil
  local function onPress(device, button)
    seen = string.format('%s %d', device, button)
    return taking
  end
  assertEqual(world.manager.press('keyboard', 5), false, 'nothing is open')

  world.surface(world.column { world.button 'under' }, nil, nil, onPress)
  assertEqual(world.manager.press('keyboard', 5), false, 'a press it leaves goes on')
  assertEqual(seen, 'keyboard 5', 'and it was offered')
  taking = true
  assertEqual(world.manager.press('controller', 7), true, 'one it takes does not')

  local cover = world.surface(world.column { world.button 'over' })
  assertEqual(world.manager.press('keyboard', 5), false, 'one beneath another is not asked')
  world.manager.close(cover)
  assertEqual(world.manager.press('keyboard', 5), true, 'until it is on top again')
end

local function testASurfaceHearsWhereFocusIs()
  local world = newWorld()
  local seen = {}
  local surface = world.surface(
    world.column { world.button 'a', world.button 'b' },
    nil,
    nil,
    nil,
    function(layout) seen[#seen + 1] = layout and layout.name or 'none' end
  )
  world.go(surface, 'down', 'down')
  world.manager.refresh(surface)
  world.manager.focus(surface, nil)
  assertEqual(table.concat(seen, ' '), 'a b none', 'each change once, and nothing in between')
end

local function testFocusWalksAListBuiltOnDemand()
  local world = newWorld()
  local list = listOf(world, 100)
  local scroller = world.registry.controller(list)
  local surface = world.surface(world.row { world.button 'side', list })

  local _, lastBuilt = scroller.builtRange()
  assert(lastBuilt < 20, 'only the first rows are built')

  world.go(surface, 'down', 'right')
  assertEqual(world.name(surface), 'row 1', 'entering the list')
  for _ = 1, 40 do
    world.go(surface, 'down')
  end
  assertEqual(world.name(surface), 'row 41', 'focus reaches a row that was not built at first')
  assertEqual(scroller.offset(), 41 * 20 - 100, 'and the list scrolled just far enough to show it')
  assertEqual(world.litCount(), 1, 'one row shows focus')

  for _ = 1, 100 do
    world.go(surface, 'down')
  end
  assertEqual(world.name(surface), 'row 100', 'focus stops at the last row')
  assertEqual(world.go(surface, 'down'), false, 'and goes no further')

  world.go(surface, 'up')
  assertEqual(world.name(surface), 'row 99', 'Up comes back')
  assertEqual(world.go(surface, 'left'), true, 'Left leaves the list')
  assertEqual(world.name(surface), 'side', 'for what is beside it')
end

local function testTheWheelCanTakeTheFocusedRowAway()
  local world = newWorld()
  local list = listOf(world, 200)
  local scroller = world.registry.controller(list)
  local surface = world.surface(world.column { list })

  for _ = 1, 10 do
    world.go(surface, 'down')
  end
  assertEqual(world.name(surface), 'row 10', 'focused')

  -- The player scrolls far enough that row 10 is no longer built.
  scroller.scrollTo(100 * 20)
  world.manager.touch()
  world.manager.flush()
  assertEqual(scroller.offset(), 100 * 20, 'the view stays where the player put it')
  assertEqual(world.name(surface), nil, 'no control is reported as focused')
  assertEqual(world.litCount(), 0, 'and none shows focus')

  -- A nearer scroll that keeps the row built keeps its look too.
  scroller.scrollTo(12 * 20)
  world.manager.touch()
  world.manager.flush()
  assertEqual(world.name(surface), 'row 10', 'the row shows focus again once it is built')
  assertEqual(scroller.offset(), 12 * 20, 'without the view being pulled back to it')

  scroller.scrollTo(100 * 20)
  world.manager.touch()
  world.manager.flush()
  world.go(surface, 'down')
  assertEqual(world.name(surface), 'row 11', 'the next move starts from the row that held focus')
  assertEqual(scroller.offset(), 9 * 20, 'after scrolling back to bring that row to the top')

  -- The list shrinks under an off-screen focus: the row is gone, so focus goes to one that is left.
  scroller.scrollTo(100 * 20)
  world.manager.touch()
  world.manager.flush()
  scroller.setItemCount(5)
  world.manager.touch()
  world.manager.flush()
  world.go(surface, 'down')
  local landed = world.name(surface)
  assert(landed and StrFind(landed, 'row', 1, true), 'focus lands on a row that still exists')
end

local function testAStaticScrollingListScrollsToo()
  local world = newWorld()
  local rows = {}
  for index = 1, 30 do
    rows[index] = world.build('listItem', { name = StrFormat('row %d', index), label = 'row' })
  end
  local list = world.build('list', {
    scroll = true,
    itemHeight = 20,
    children = rows,
    props = { size = Vector2(200, 100) },
  })
  local scroller = world.registry.controller(list)
  local surface = world.surface(world.column { world.button 'above', list })

  world.go(surface, 'down')
  for _ = 1, 12 do
    world.go(surface, 'down')
  end
  assertEqual(world.name(surface), 'row 12', 'focused')
  assertEqual(
    scroller.offset(),
    12 * 20 - 100,
    'a list with every row built scrolls to the focused one'
  )
  for _ = 1, 12 do
    world.go(surface, 'up')
  end
  assertEqual(world.name(surface), 'above', 'Up leaves the list at its top')
end

local function testAScrollContainerShowsAPositionedChild()
  local world = newWorld()
  local placed = {}
  for index = 1, 10 do
    placed[index] = world.button(StrFormat('placed %d', index), {
      props = { position = Vector2(0, (index - 1) * 40), size = Vector2(100, 30) },
    })
  end
  local container = world.build('scroll', {
    contentSize = 400,
    props = { size = Vector2(200, 100) },
    children = placed,
  })
  local scroller = world.registry.controller(container)
  local surface = world.surface(world.row { world.button 'side', container })

  world.go(surface, 'down', 'right')
  assertEqual(world.name(surface), 'placed 1', 'entering the container')
  for _ = 1, 5 do
    world.go(surface, 'down')
  end
  assertEqual(world.name(surface), 'placed 6', 'Down steps through a vertical container')
  assertEqual(
    scroller.offset(),
    5 * 40 + 30 - 100,
    'which scrolls just far enough to show the child'
  )
  world.go(surface, 'up', 'up', 'up', 'up')
  assertEqual(scroller.offset(), 40, 'and back up to show one above the view')
  assertEqual(world.go(surface, 'left'), true, 'Left leaves a vertical container')
  assertEqual(world.name(surface), 'side', 'for what is beside it')

  -- Without a position there is nothing to scroll to.
  local loose = world.build('scroll', {
    contentSize = 400,
    props = { size = Vector2(200, 100) },
    children = { world.column { world.button 'x', world.button 'y' } },
  })
  local looseSurface = world.surface(world.column { loose })
  world.go(looseSurface, 'down', 'down')
  assertEqual(world.name(looseSurface), 'y', 'focus still moves')
  assertEqual(world.registry.controller(loose).offset(), 0, 'but nothing scrolls')
end

local function testNothingKeepsALayoutAlive()
  -- Luau only reports memory; the collection this test needs is asked for where it can be.
  if not PCall(collectgarbage, 'collect') then return end

  local world = newWorld()
  local weak = setmetatable({}, { __mode = 'v' })
  do
    weak.list = listOf(world, 50)
    weak.slider = world.build('slider', { value = 1, min = 0, max = 2 })
    weak.selector = world.build('selector', { items = { 'x', 'y' } })
    weak.tabs = world.build('tabs', { items = { 'x', 'y' } })
    weak.collapsible = world.build('collapsible', { title = 'c', children = { world.button 'in' } })
    weak.scroll = world.build('scroll', { contentSize = 400, props = { size = Vector2(100, 100) } })
    weak.root = world.column {
      weak.list,
      weak.slider,
      weak.selector,
      weak.tabs,
      weak.collapsible,
      weak.scroll,
    }

    local surface, holder = world.surface(weak.root)
    world.go(surface, 'down', 'down', 'down', 'down', 'down', 'down')
    world.lit = {}
    holder.root = nil
    world.manager.close(surface)
  end

  -- A compiled trace holds the tables it was specialised on, and which loops have compiled by now
  -- differs from one run to the next. Dropping the traces leaves only what the code itself holds.
  if jit then jit.flush() end
  collectgarbage 'collect'
  collectgarbage 'collect'
  for name in
    next,
    { list = 1, slider = 1, selector = 1, tabs = 1, collapsible = 1, scroll = 1, root = 1 }
  do
    assert(weak[name] == nil, StrFormat('%s is still held after its surface closed', name))
  end
end

testOrderFollowsDeclaration()
testACompositeIsOneStop()
testMovementFollowsRowsAndColumns()
testFirstMoveStartsAtTheNearEnd()
testRowsOfRowsBehaveAsAGrid()
testWrapIsOptIn()
testHandPlacedChildrenStepInDeclarationOrder()
testFocusSurvivesReplacedContent()
testActivateAndCancel()
testControlsUseTheirOwnIntents()
testTheTopSurfaceReceivesIntents()
testTheTopSurfaceMayTakeAPress()
testASurfaceHearsWhereFocusIs()
testFocusWalksAListBuiltOnDemand()
testTheWheelCanTakeTheFocusedRowAway()
testAStaticScrollingListScrollsToo()
testAScrollContainerShowsAPositionedChild()
testNothingKeepsALayoutAlive()

-- The engine gives a Container's children no width to fill, so a row with a secondary text has to be
-- a Flex for that text to reach the far side.
do
  local row = newWorld().build('listItem', {
    label = 'Detect Creature',
    secondary = '19/63',
    labelProps = { textSize = 16 },
    secondaryProps = { textSize = 16 },
  })
  assertEqual(row.type, ui.TYPE.Flex, 'a row with a secondary text')
  assert(row.props.horizontal and row.external.stretch == 1, 'the row spans its list')
  assertEqual(row.content[2].external.grow, 1, 'the label takes the room between')
  assertEqual(row.content[3].props.text, '19/63', 'the secondary text is last')
  assertEqual(row.content[1].props.size.y, 20, 'the row is as tall as one without')
end

print 'H3UI focus tests passed'
