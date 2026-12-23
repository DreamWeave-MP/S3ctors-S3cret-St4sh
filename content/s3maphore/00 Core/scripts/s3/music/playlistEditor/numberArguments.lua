---@module 'doc.s3maphoreTypes'
---@omw-context player

---The arguments of a rule that are one number each, such as how far away something may be: what a
---summary says for them, and the field they are typed in.

local Text = require 'scripts.s3.music.text'

local MathFloor, ToNumber, ToString = math.floor, tonumber, tostring

local LargestDistance, MostPeople = 8192, 1000

---@param text string
---@param most number
---@return integer? value Nil when it is not a whole number from 1 up to the most.
local function parseWhole(text, most)
  local value = ToNumber(text)
  if value and value >= 1 and value <= most and value == MathFloor(value) then return value end
end

---@param share number
---@return integer
local function asPercent(share) return MathFloor(100 * share + 0.5) end

---@type table<string, S3maphoreNumberArgument>
return {
  distance = {
    label = 'FieldDistance',
    parse = function(text)
      local value = parseWhole(text, LargestDistance)
      if value then return value end
      return nil, Text('ProblemDistance', { most = LargestDistance })
    end,
    shown = function(value) return value end,
    spoken = function(value) return ToString(value) end,
  },
  people = {
    label = 'FieldPeople',
    parse = function(text)
      local value = parseWhole(text, MostPeople)
      if value then return value end
      return nil, Text('ProblemPeople', { most = MostPeople })
    end,
    shown = function(value) return value end,
    -- A number, for the message to pick its words by.
    spoken = function(value) return value end,
  },
  share = {
    label = 'FieldShare',
    parse = function(text)
      local value = parseWhole(text, 100)
      if value then return value / 100 end
      return nil, Text 'ProblemShare'
    end,
    shown = asPercent,
    spoken = function(value) return Text('Percent', { value = ToString(asPercent(value)) }) end,
  },
}
