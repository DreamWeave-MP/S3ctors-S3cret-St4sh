---@omw-context none

package.path = 'content/s3maphore/00 Core/?.lua;tests/?.lua;' .. package.path

package.loaded['openmw.core'] = { l10n = require('support.l10n').l10n }

local PlaylistPriority = require 'doc.playlistPriority'
local makeScale = require 'scripts.s3.music.playlistEditor.priority'

local StrFormat = string.format

---@param priority number
---@return string
local function categoryOf(priority)
  return priority <= 50 and 'Special' or priority <= 200 and 'Battle' or 'Explore'
end

local scale = makeScale(categoryOf)

---@param priority number
---@param name string
---@param offset number
---@return nil
local function splits(priority, name, offset)
  local tier, away = scale.split(priority)
  assert(
    tier.name == name and away == offset,
    StrFormat('%s is %s %+g, expected %s %+g', priority, tier.name, away, name, offset)
  )
end

local tiers, count = scale.tiers(), 0
for name, value in next, PlaylistPriority do
  count = count + 1
  splits(value, name, 0)
end
assert(#tiers == count, 'a tier is missing')
assert(tiers[1].name == 'Special' and tiers[count].name == 'Never', 'the winner comes first')
for index = 2, count do
  assert(tiers[index - 1].value < tiers[index].value, 'tiers are out of order')
end
assert(#scale.tiers 'Battle' == 2, 'a category has only its own tiers')

splits(699, 'CellMatch', -1)
splits(601, 'Tileset', 1)
splits(398, 'Faction', -2)
splits(650, 'CellMatch', -50)
splits(699.5, 'CellMatch', -0.5)
splits(0, 'Special', -50)
-- The nearest number is in another category, where the playlist is not.
splits(201, 'TimeOfDay', -99)
splits(51, 'BattleMod', -139)

for priority = -20, 1000 do
  local tier, away = scale.split(priority)
  assert(tier.value + away == priority, 'the parts add up to something else')
  assert(categoryOf(tier.value) == categoryOf(priority), 'the tier is in another category')
end

assert(scale.shift(700, -1) == 699 and scale.shift(700, 10) == 710)
assert(scale.shift(1000, 1) == nil, 'over the highest')
assert(scale.shift(201, -1) == nil and scale.shift(200, 1) == nil, 'out of its category')
assert(scale.shift(math.huge, -1) == nil, 'Never has no steps')

for _, tier in next, tiers do
  if tier.name == 'TimeOfDay' then assert(tier.label == 'Time of day', tier.label) end
end

print 'S3maphore playlist editor priority tests passed'
