---@module 'doc.s3maphoreTypes'
---@omw-context player

---What the places the player is in are called, from the smallest to the largest, and the rule for each.

local Choices = require 'scripts.s3.music.playlistEditor.choices'
local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Text = require 'scripts.s3.music.text'

local StrMatch = string.match

---@return S3maphorePlaceAnswer[]
return function()
  local rule = PlaylistConditions.rule
  ---@type S3maphorePlaceAnswer[]
  local result = {}

  local here = Choices.here 'place' --[[@as string?]]
  local town = here and StrMatch(here, '^(.-),')
  if here and town then
    local name = ConditionTree.titled(here)
    result[#result + 1] = {
      kind = 'place',
      label = Text('InPlace', { place = name }),
      name = name,
      rule = rule('cellNameExact', { here }),
    }
  end
  if here then
    -- A town by what its name starts with, which finds the houses in it too.
    town = town or here
    local name = ConditionTree.titled(town)
    result[#result + 1] = {
      kind = 'town',
      label = Text('InTown', { place = name }),
      name = name,
      rule = rule('cellNameMatch', { allowed = { town }, disallowed = {} }),
    }
  end

  local marker = Choices.here 'marker' --[[@as string?]]
  if marker then
    local name = Choices.name('MusicMarker', marker)
    result[#result + 1] = {
      kind = 'marker',
      label = Text('NearMarker', { marker = name }),
      name = name,
      rule = rule('musicMarker', { marker }),
    }
  end

  local region = Choices.here 'region' --[[@as string?]]
  if region then
    local name = Choices.name('Region', region)
    result[#result + 1] = {
      kind = 'region',
      label = Text('InRegion', { region = name }),
      name = name,
      rule = rule('region', { region }),
    }
  end
  return result
end
