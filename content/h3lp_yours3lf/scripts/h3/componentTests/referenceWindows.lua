---@omw-context player

---The scrolling reference windows of the vanilla parity harness, live: the same reconstructions
---the parity captures take, built through a scope so that they scroll, take focus and drag. They
---show the game as it is and change nothing in it.
---@module 'scripts.h3.componentTests.referenceWindows'

local I = require 'openmw.interfaces'
local nearby = require 'openmw.nearby'
local self = require 'openmw.self'
local types = require 'openmw.types'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local StrFormat, UtilVector2 = string.format, util.vector2

local NoticePosition, NoticeSize = UtilVector2(80, 80), UtilVector2(420, 96)

---@param objects openmw.LObject[]
---@param wanted fun(object: openmw.LObject): boolean
---@return openmw.LObject?
local function nearest(objects, wanted)
  local found, distance
  for index = 1, #objects do
    local object = objects[index]
    local away = (object.position - self.position):length()
    if wanted(object) and (not distance or away < distance) then
      found, distance = object, away
    end
  end

  return found
end

-- A container whose contents Lua can see. One with leveled contents shows as empty until the
-- game has resolved it for good.
---@return openmw.LObject?
local function fullContainer()
  return nearest(
    nearby.containers,
    function(object) return #types.Container.inventory(object):getAll() > 0 end
  )
end

---@return openmw.LObject?
local function someone()
  return nearest(
    nearby.actors,
    function(object)
      return types.NPC.objectIsInstance(object) and not types.Player.objectIsInstance(object)
    end
  )
end

-- The harness has no game to move items in, so a drop is only reported.
---@param source H3UI.DragSlot
---@param target H3UI.DragSlot
---@return nil
local function reportDrop(source, target)
  ui.showMessage(StrFormat('%s dropped on %s', source.name, target.name))
end

---@param layout string The vanilla layout the window stands for.
---@param find? fun(): openmw.LObject? The object the window is about.
---@param missing? string What to say when there is none.
---@return fun(invalidate?: fun()): openmw.ui.Layout
local function window(layout, find, missing)
  return function(invalidate)
    local scope = I.H3UI.scope { invalidate = invalidate }
    local object = find and find()
    if find and not object then
      return scope.window {
        title = layout,
        position = NoticePosition,
        size = NoticeSize,
        children = { scope.text { text = missing } },
      }
    end

    -- The reconstructions bring the engine's layouts and skins with them, some 14,000 lines of
    -- table, so they load when a window is first asked for.
    local reconstructions = require 'scripts.h3.parity.reconstructions'

    ---@type H3UI.ParityManifestEntry
    local entry = {
      group = 'main',
      layout = layout,
      masks = {},
      object = object,
      opens = { kind = 'target' },
      state = '',
      status = 'fixture',
    }

    return reconstructions[layout](entry, scope, { invalidate = invalidate, onDrop = reportDrop })
  end
end

return {
  statsWindow = window 'stats_window',
  inventoryWindow = window 'inventory_window',
  spellWindow = window 'spell_window',
  containerWindow = window(
    'container_window',
    fullContainer,
    'No container with anything in it is near the player.'
  ),
  dialogueWindow = window('dialogue_window', someone, 'No one is near the player.'),
}
