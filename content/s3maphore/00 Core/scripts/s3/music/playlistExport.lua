---@module 'doc.s3maphoreTypes'
---@omw-context player

---A playlist as a file for someone else, which their playlist window can read and change too.

local Conditions = require 'scripts.s3.music.playlistConditions'
local MarkerSizes = require 'scripts.s3.music.markerSizes'
local Reconciler = require 'scripts.s3.music.playlistReconciler'

local MathHuge, StrFormat, TableConcat = math.huge, string.format, table.concat

local Fields = {
  'id',
  'trigger',
  'stinger',
  'priority',
  'active',
  'randomize',
  'cycleTracks',
  'playOneTrack',
  'silent',
  'interruptMode',
  'fadeOut',
  'tracks',
  'fallback',
  'silenceBetweenTracks',
  'exclusions',
}

---What to place in OpenMW-CS for a place that reaches as far.
---@param radius number
---@return string recordId Of the marker to clone.
---@return number scale
local function asMarker(radius)
  local size = MarkerSizes[1]
  for index = 2, #MarkerSizes do
    if MarkerSizes[index].radius <= radius then size = MarkerSizes[index] end
  end
  return size.id, radius / size.radius
end

---@param id string
---@param entry S3maphorePlaylistEditorWorking
---@param source? { playlist: S3maphorePlaylist }
---@param spots? S3maphoreMusicSpot[] What the player made in the game for it.
---@return string lua
return function(id, entry, source, spots)
  Reconciler.validateEntry(id, entry)
  local playlist = source and Reconciler.copy(source.playlist) or { id = id }
  for index = 1, #Reconciler.properties do
    local key = Reconciler.properties[index]
    playlist[key] = entry.properties[key]
  end

  local lines = {
    '-- S3maphore playlist: paste it under New playlist, or put it in a Playlists folder.',
    'return {',
    '  {',
  }
  for index = 1, #Fields do
    local key = Fields[index]
    local value = playlist[key]
    if key == 'tracks' and value then
      lines[#lines + 1] = '    tracks = {'
      for position = 1, #value do
        lines[#lines + 1] = StrFormat('      %s,', Conditions.literal(value[position]))
      end
      lines[#lines + 1] = '    },'
    elseif value ~= nil then
      local rendered = value == MathHuge and 'math.huge' or Conditions.literal(value)
      lines[#lines + 1] = StrFormat('    %s = %s,', key, rendered)
    end
  end

  local condition = Conditions.source(Conditions.deserialize(entry.condition), '    ')
  lines[#lines + 1] = StrFormat('    condition = %s,', condition)
  if spots and #spots > 0 then
    lines[#lines + 1] = '    spots = {'
    for index = 1, #spots do
      local spot = spots[index]
      local marker, scale = asMarker(spot.radius)
      lines[#lines + 1] = StrFormat(
        '      -- In OpenMW-CS: a clone of %s with this name, scale %.2f, at %d, %d, %d.',
        marker,
        scale,
        spot.x,
        spot.y,
        spot.z
      )
      lines[#lines + 1] = StrFormat('      %s,', Conditions.literal(spot))
    end
    lines[#lines + 1] = '    },'
  end
  lines[#lines + 1] = '  },'
  lines[#lines + 1] = '}'
  return TableConcat(lines, '\n')
end
