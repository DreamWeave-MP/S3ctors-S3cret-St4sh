---@module 'doc.s3maphoreTypes'
---@omw-context player

---What is wrong with the objects a rule asks about, for whoever wrote it. Such a rule never matches,
---or not everywhere it was meant to.

local Records = require 'scripts.s3.music.nearby.records'
local Text = require 'scripts.s3.music.text'
local Tilesets = require 'doc.tilesets'

local StrFind, TableConcat, next = string.find, table.concat, next

local ShownValues = 3

local Mistakes = {}

---@param values string[]
---@return string
local function shown(values)
  if #values <= ShownValues then return TableConcat(values, Text 'ListSeparator') end
  return Text('ListMore', {
    count = #values - ShownValues,
    items = TableConcat(values, Text 'ListSeparator', 1, ShownValues),
  })
end

---@param objects string[]|{ tileset: string } As a condition stores them.
---@param isKnown fun(recordId: string): boolean
---@param message string For IDs that nothing has.
---@return string? problem
local function missing(objects, isKnown, message)
  local tileset = objects.tileset
  if tileset then
    for recordId in next, Tilesets[tileset] do
      if isKnown(recordId) then return end
    end
    return Text('ProblemNoTileset', { tileset = tileset })
  end

  if #objects == 0 then return Text 'ProblemNoObjectsNamed' end
  local unknown = {}
  for index = 1, #objects do
    if not isKnown(objects[index]) then unknown[#unknown + 1] = objects[index] end
  end
  return unknown[1] and Text(message, { ids = shown(unknown) }) or nil
end

---@param objects string[]|{ tileset: string }
---@return string? problem
function Mistakes.objects(objects) return missing(objects, Records.exists, 'ProblemNoObject') end

---@param objects string[]|{ tileset: string }
---@return string? problem
function Mistakes.pieces(objects) return missing(objects, Records.isPiece, 'ProblemNoPiece') end

---@param patterns CellMatchPatterns
---@return string? problem
function Mistakes.patterns(patterns)
  local allowed = patterns.allowed
  local isBlank = true
  for index = 1, #allowed do
    if StrFind(allowed[index], '%S') then isBlank = false end
  end
  if isBlank then return Text 'ProblemNoObjectsNamed' end

  local count = Records.matching(patterns).count
  if count == 0 then return Text('ProblemNoMatch', { values = shown(allowed) }) end
  if count > Records.MostMatches then
    return Text(
      'ProblemManyMatches',
      { count = count, most = Records.MostMatches, values = shown(allowed) }
    )
  end
end

return Mistakes
