---@module 'doc.s3maphoreTypes'
---@omw-context none

---Find what somebody meant by a name they wrote on a folder or in a record.

local Floor, Max, Min, StrByte, StrFind, StrGsub, StrLower =
  math.floor, math.max, math.min, string.byte, string.find, string.gsub, string.lower

local NameMatch = {}

---A name as every way to write it has it: in lower case, with a space for an underscore, and without
---what a file name cannot have.
---@param name string
---@return string
function NameMatch.fold(name)
  local folded = StrGsub(StrLower(name), '[<>:"|?*\']', '')
  folded = StrGsub(folded, '[_%s]+', ' ')
  return (StrGsub(StrGsub(folded, '^ ', ''), ' $', ''))
end

local fold = NameMatch.fold

---How many letters are to be added, left out or changed to get from one name to another.
---@param left string
---@param right string
---@return integer
local function distance(left, right)
  local row = {}
  for column = 0, #right do
    row[column] = column
  end

  for line = 1, #left do
    local diagonal, letter = row[0], StrByte(left, line)
    row[0] = line
    for column = 1, #right do
      local cost = letter == StrByte(right, column) and diagonal or diagonal + 1
      diagonal = row[column]
      row[column] = Min(cost, diagonal + 1, row[column - 1] + 1)
    end
  end

  return row[#right]
end

---The name most like another. Nil when none is close enough to have been meant.
---@param name string
---@param names string[]
---@return string?
function NameMatch.nearest(name, names)
  local wanted = fold(name)
  local best, fewest = nil, Max(1, Floor(#wanted / 3)) + 1

  for index = 1, #names do
    local candidate = fold(names[index])
    local count = fewest
    if #wanted > 2 and StrFind(candidate, wanted, 1, true) then
      count = 1
    elseif Max(#candidate - #wanted, #wanted - #candidate) < fewest then
      count = distance(wanted, candidate)
    end
    if count < fewest then
      best, fewest = names[index], count
    end
  end

  return best
end

return NameMatch
