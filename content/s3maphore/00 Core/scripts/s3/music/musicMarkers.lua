---@module 'doc.s3maphoreTypes'
---@omw-context player

---The music markers there are: activators whose ID starts with one that S3maphore ships, and whose
---Name is a music folder or a playlist. Every marker of a Name is a part of one place.

local types = require 'openmw.types'

local LoadProblems = require 'scripts.s3.music.loadProblems'
local Text = require 'scripts.s3.music.text'

local StrFind, StrFormat, StrGsub, StrLower, StrMatch, StrSub, next =
  string.find, string.format, string.gsub, string.lower, string.match, string.sub, next

local Prefix = 's3m_marker'
-- A speaker looks the same, see worldMusic.lua.
local SpeakerPrefix = 's3m_speaker'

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

---How far a marker reaches by the start of its ID, and whether that is all of it.
---@param recordId string
---@return number? radius
---@return boolean? isTemplate
local function sizeOf(recordId)
  for size, radius in next, Radii do
    local template = StrFormat('%s_%s', Prefix, size)
    if StrSub(recordId, 1, #template) == template then return radius, recordId == template end
  end
end

---@param into S3maphoreMusicMarkers
---@param recordId string
---@param name string
---@return nil
local function add(into, recordId, name)
  local radius, isTemplate = sizeOf(recordId)
  if not radius then return LoadProblems.add(recordId, Text 'MarkerWrongId') end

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
    elseif
      StrSub(recordId, 1, #SpeakerPrefix) ~= SpeakerPrefix
      and StrFind(StrLower(record.model or ''), 'editormarker.nif', 1, true)
    then
      local name = trimmed(record.name or '')
      if name ~= '' then
        found.strays[#found.strays + 1] = { id = StrLower(name), name = name, recordId = recordId }
      end
    end
  end
  return found
end

return MusicMarkers
