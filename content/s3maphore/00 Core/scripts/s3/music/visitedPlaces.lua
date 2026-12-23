---@module 'doc.s3maphoreTypes'
---@omw-context global

---Tells a player what the cells they have been to are called, which only a global script can look up.
---One without a name is left out, and so is one that is no longer in the game.

local world = require 'openmw.world'

local pcall = pcall

---@param request S3maphoreVisitedCellsRequest
---@return nil
return function(request)
  local player, ids, names = request[1], request[2], {}
  for index = 1, #ids do
    local found, cell = pcall(world.getCellById, ids[index])
    if found and cell and cell.name ~= '' then names[#names + 1] = cell.name end
  end
  player:sendEvent('S3maphorePlacesVisited', names)
end
