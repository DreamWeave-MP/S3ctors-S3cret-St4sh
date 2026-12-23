---@module 'doc.s3maphoreTypes'
---@omw-context player

---A playlist as a file for someone else, which their playlist window can read and change too.

local Conditions = require 'scripts.s3.music.playlistConditions'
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

---@param id string
---@param entry S3maphorePlaylistEditorWorking
---@param source? { playlist: S3maphorePlaylist }
---@return string lua
return function(id, entry, source)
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
  lines[#lines + 1] = '  },'
  lines[#lines + 1] = '}'
  return TableConcat(lines, '\n')
end
