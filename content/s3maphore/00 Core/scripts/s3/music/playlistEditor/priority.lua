---@module 'doc.s3maphoreTypes'
---@omw-context player

---A playlist's priority as the player sees it: one of the PlaylistPriority tiers, and how far above
---or below it.

local PlaylistPriority = require 'doc.playlistPriority'

local MathAbs, MathHuge, Next, StrFormat, StrGsub, StrLower, TableSort =
  math.abs, math.huge, next, string.format, string.gsub, string.lower, table.sort

---@param before string
---@param after string
---@return string
local function spaced(before, after) return StrFormat('%s %s', before, StrLower(after)) end

---@type S3maphorePriorityTier[]
local Tiers = {}
for name, value in Next, PlaylistPriority do
  local label = StrGsub(name, '(%l)(%u)', spaced)
  Tiers[#Tiers + 1] = { name = name, label = label, value = value }
end
TableSort(
  Tiers,
  ---@param left S3maphorePriorityTier
  ---@param right S3maphorePriorityTier
  ---@return boolean
  function(left, right) return left.value < right.value end
)

---@param categoryOf fun(priority: number): string
---@return S3maphorePriorityScale
return function(categoryOf)
  local scale = {}

  ---The tiers from the one that wins over all others to the one that never plays.
  ---@param category? string Only this category's.
  ---@return S3maphorePriorityTier[]
  function scale.tiers(category)
    local result = {}
    for index = 1, #Tiers do
      local tier = Tiers[index]
      if not category or categoryOf(tier.value) == category then result[#result + 1] = tier end
    end
    return result
  end

  ---The nearest tier of the same category, and what is added to it. Between two it is the later one,
  ---since a playlist is mostly put just ahead of its tier.
  ---@param priority number
  ---@return S3maphorePriorityTier tier
  ---@return number offset
  function scale.split(priority)
    local tiers = scale.tiers(categoryOf(priority))
    local nearest = tiers[#tiers]
    if priority == MathHuge then return nearest, 0 end

    local distance = MathHuge
    for index = 1, #tiers do
      local tier = tiers[index]
      local away = MathAbs(priority - tier.value)
      if tier.value ~= MathHuge and away <= distance then
        nearest, distance = tier, away
      end
    end
    return nearest, priority - nearest.value
  end

  ---A priority moved by some steps, or nil when that would take it out of its category.
  ---@param priority number
  ---@param by number
  ---@return number?
  function scale.shift(priority, by)
    local moved = priority + by
    if priority == MathHuge or moved > PlaylistPriority.Explore then return end
    if categoryOf(moved) ~= categoryOf(priority) then return end
    return moved
  end

  return scale
end
