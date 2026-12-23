---@module 'doc.s3maphoreTypes'
---@omw-context player

---Has the objects that rules about nearby ones ask for looked for from the start, and reports what
---is wrong with them.

local LoadProblems = require 'scripts.s3.music.loadProblems'
local Mistakes = require 'scripts.s3.music.nearby.mistakes'
local Placements = require 'scripts.s3.music.placements'
local Records = require 'scripts.s3.music.nearby.records'
local Tilesets = require 'doc.tilesets'

local next = next

---@param problem string?
---@return nil
local function report(problem)
  if problem then LoadProblems.remark(problem) end
end

return {
  ---@param objects string[]|{ tileset: string }
  ---@return nil
  nearObject = function(objects)
    report(Mistakes.objects(objects))
    if objects.tileset then
      for recordId in next, Tilesets[objects.tileset] do
        Placements.watch(recordId)
      end
      return
    end
    for index = 1, #objects do
      Placements.watch(objects[index])
    end
  end,

  ---@param patterns CellMatchPatterns
  ---@return nil
  nearObjectMatch = function(patterns)
    report(Mistakes.patterns(patterns))
    local recordIds = Records.matching(patterns).recordIds
    for index = 1, #recordIds do
      Placements.watch(recordIds[index])
    end
  end,

  ---@param objects string[]|{ tileset: string }
  ---@return nil
  tilesetShare = function(objects) report(Mistakes.pieces(objects)) end,
}
