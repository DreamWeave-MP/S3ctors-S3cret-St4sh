---@omw-context global

local storage = require 'openmw.storage'

local BasePlacement = require 'scripts.s3.dr1p.basePlacement'
local Skeleton = require('scripts.s3.dr1p.enum').Skeleton

-- The placement data is too big for every NPC to load its own copy, so it's loaded once, here.
-- Every script that reads a key gets the same read-only table.
---@param sectionName string
---@param placements table<string, table>
local function publish(sectionName, placements)
  local section = storage.globalSection(sectionName)
  section:setLifeTime(storage.LIFE_TIME.Temporary)
  section:reset(placements)
end

-- Section keys must be strings, so skeletons go by name.
local basePlacements = {}
for name, index in next, Skeleton do
  basePlacements[name] = BasePlacement[index]
end

publish('DR1PBasePlacement', basePlacements)
publish('DR1PGearPlacement', require 'scripts.s3.dr1p.gearPlacement')
publish('DR1PHeadPlacement', require 'scripts.s3.dr1p.headPlacement')
publish('DR1PRacePlacement', require 'scripts.s3.dr1p.racePlacement')
