---@module 'doc.s3maphoreTypes'
---@omw-context player

---The music markers there are: activators whose ID starts with one that S3maphore ships, and whose
---Name is a music folder or a playlist. Every marker of a Name is a part of one place.

local types = require 'openmw.types'

local LoadProblems = require 'scripts.s3.music.loadProblems'
local Text = require 'scripts.s3.music.text'

local StrFind, StrFormat, StrGsub, StrLower, StrMatch, StrSub =
  string.find, string.format, string.gsub, string.lower, string.match, string.sub

local Prefix = 's3m_marker'

-- How far each reaches at its usual scale.
---@type table<string, number>
local Radii = { small = 1024, medium = 2048, large = 4096, huge = 8192 }

local MusicMarkers = {}

---@type S3maphoreMusicMarkers?
local found

---What was typed as a Name, however the folder was written.
---@param name string
---@return string
local function trimmed(name)
  name = StrMatch(StrGsub(name, '\\', '/'), '^%s*(.-)[%s/]*$')
  if StrLower(StrSub(name, 1, 6)) == 'music/' then name = StrSub(name, 7) end
  return name
end

---@param into S3maphoreMusicMarkers
---@param recordId string
---@param name string
---@return nil
local function add(into, recordId, name)
  local size = StrMatch(recordId, '^s3m_marker_(%a+)')
  local radius = size and Radii[size]
  if not radius then return LoadProblems.add(recordId, Text 'MarkerWrongId') end

  local isTemplate = recordId == StrFormat('%s_%s', Prefix, size)
  if name == '' then
    if isTemplate then
      into.templates[#into.templates + 1] = recordId
    else
      LoadProblems.add(recordId, Text 'MarkerNoName')
    end
    return
  end
  if isTemplate then LoadProblems.add(recordId, Text('MarkerTemplate', { name = name })) end

  local placeId = StrLower(name)
  if not into.places[placeId] then
    local place = { id = placeId, name = name, recordId = recordId }
    into.places[placeId], into.places[#into.places + 1] = place, place
  end
  into.markers[#into.markers + 1] = { place = placeId, radius = radius, recordId = recordId }
end

---@return S3maphoreMusicMarkers
function MusicMarkers.all()
  if found then return found end
  found = { markers = {}, places = {}, strays = {}, templates = {} }

  local records = types.Activator.records
  for index = 1, #records do
    local record = records[index]
    local recordId = StrLower(record.id)
    if StrSub(recordId, 1, #Prefix) == Prefix then
      add(found, recordId, trimmed(record.name or ''))
    elseif StrFind(StrLower(record.model or ''), 'editormarker.nif', 1, true) then
      local name = trimmed(record.name or '')
      if name ~= '' then
        found.strays[#found.strays + 1] = { id = StrLower(name), name = name, recordId = recordId }
      end
    end
  end
  return found
end

return MusicMarkers
