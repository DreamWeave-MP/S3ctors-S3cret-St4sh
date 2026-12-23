---@module 'doc.s3maphoreTypes'
---@omw-context global

---Whether there are places of the names that a player script asks about.

local world = require 'openmw.world'

local StrLower, pcall = string.lower, pcall

local CellNames = {}

---The game also finds the wilderness of a region by the region's name, but no place is called that.
---@param name string In lower case.
---@return boolean
local function exists(name)
  local found, cell = pcall(world.getCellByName, name)
  return found and cell ~= nil and StrLower(cell.name) == name
end

---@param request S3maphoreCellNamesRequest
---@return nil
function CellNames.find(request)
  local missing = {}
  for index = 1, #request.names do
    local name = request.names[index]
    if not exists(name) then missing[#missing + 1] = name end
  end
  if #missing > 0 then request.player:sendEvent('S3maphoreCellsNotFound', missing) end
end

return CellNames
