---@omw-context player

---The object a parity capture opens a window on.
---@module 'scripts.h3.parity.target'

local nearby = require 'openmw.nearby'
local self = require 'openmw.self'

---The nearest container or actor of a record, or nil when none is in the loaded cells.
---@param recordId string
---@return openmw.core.GameObject?
return function(recordId)
  local found, distance
  for _, objects in next, { nearby.containers, nearby.actors } do
    for index = 1, #objects do
      local object = objects[index]
      local away = (object.position - self.position):length()
      if object.recordId == recordId and (not distance or away < distance) then
        found, distance = object, away
      end
    end
  end
  return found
end
