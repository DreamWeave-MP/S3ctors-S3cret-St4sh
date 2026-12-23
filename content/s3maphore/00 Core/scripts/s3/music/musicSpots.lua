---@module 'doc.s3maphoreTypes'
---@omw-context player

---Places the player gave music to while standing in them. Playlists ask for one as they do for the
---place of a music marker. The player's own are kept with the saved game, and others came along with
---a playlist file.

local gameSelf = require 'openmw.self'

local LoadProblems = require 'scripts.s3.music.loadProblems'
local MarkerSizes = require 'scripts.s3.music.markerSizes'
local Text = require 'scripts.s3.music.text'

local Abs, Floor, Huge, StrFormat, StrGsub, StrLower, StrMatch, TableRemove, error, next, pcall, type =
  math.abs,
  math.floor,
  math.huge,
  string.format,
  string.gsub,
  string.lower,
  string.match,
  table.remove,
  error,
  next,
  pcall,
  type

-- The game's own outdoors, for an engine that does not say which one it is.
local Outdoors = 'sys::default'

local MusicSpots = {
  -- What the window offers. A music marker can be made to reach as far as each of them.
  Reaches = { 512, 768, 1024, 1536, 2048, 3072, 4096, 6144, 8192 },
}
local Farthest = MusicSpots.Reaches[#MusicSpots.Reaches]

---@type S3maphoreMusicSpot[], S3maphoreMusicSpot[]
local own, shared = {}, {}
local revision = 0

---@return nil
local function changed() revision = revision + 1 end

---@param spots S3maphoreMusicSpot[]
---@param id string
---@return integer?
local function indexOf(spots, id)
  for index = 1, #spots do
    if spots[index].id == id then return index end
  end
end

---@param value any
---@param name string What is wrong when it is not a number.
---@return number
local function numberFrom(value, name)
  if type(value) ~= 'number' or value ~= value or Abs(value) == Huge then
    error(StrFormat('%s must be a number', name), 0)
  end
  return value
end

---@param value any
---@param name string
---@return string
local function textFrom(value, name)
  local text = type(value) == 'string' and StrMatch(StrGsub(value, '%c', ' '), '^%s*(.-)%s*$')
  if not text or text == '' then error(StrFormat('%s must be a text', name), 0) end
  return text
end

---A clean copy of what a file, a saved game or someone's text says a spot is. An error says why it is
---none.
---@param value any
---@return S3maphoreMusicSpot
function MusicSpots.read(value)
  if type(value) ~= 'table' then error('a spot must be a table', 0) end
  local radius = numberFrom(value.radius, 'radius')
  if radius <= 0 or radius > Farthest then
    error(StrFormat('radius must be more than 0, and %d at most', Farthest), 0)
  end
  return {
    id = StrLower(textFrom(value.id, 'id')),
    name = textFrom(value.name or value.id, 'name'),
    radius = radius,
    space = textFrom(value.space, 'space'),
    x = numberFrom(value.x, 'x'),
    y = numberFrom(value.y, 'y'),
    z = numberFrom(value.z, 'z'),
  }
end

---Whether two are the same spot. How far it reaches can have been changed since.
---@param left S3maphoreMusicSpot
---@param right S3maphoreMusicSpot
---@return boolean
function MusicSpots.isSame(left, right)
  return left.id == right.id
    and left.space == right.space
    and left.x == right.x
    and left.y == right.y
    and left.z == right.z
end

---What distances are measured in: a cell indoors, and one world outdoors.
---@param cell openmw.core.LCell
---@return string
function MusicSpots.spaceOf(cell)
  return cell.isExterior and (cell.worldSpaceId or Outdoors) or cell.id
end

---A spot where the player stands, which is not kept yet.
---@param id string
---@param name string
---@param radius number
---@return S3maphoreMusicSpot
function MusicSpots.here(id, name, radius)
  local position = gameSelf.position
  return MusicSpots.read {
    id = id,
    name = name,
    radius = radius,
    space = MusicSpots.spaceOf(gameSelf.cell --[[@as openmw.core.LCell]]),
    x = Floor(position.x + 0.5),
    y = Floor(position.y + 0.5),
    z = Floor(position.z + 0.5),
  }
end

---For reading only.
---@param id string
---@return S3maphoreMusicSpot?
function MusicSpots.get(id)
  local index = indexOf(own, id)
  if index then return own[index] end
  index = indexOf(shared, id)
  return index and shared[index] or nil
end

---The player's own, for reading only.
---@return S3maphoreMusicSpot[]
function MusicSpots.own() return own end

---@param id string
---@return boolean
function MusicSpots.isOwn(id) return indexOf(own, id) ~= nil end

---@param visit fun(spot: S3maphoreMusicSpot)
---@return nil
function MusicSpots.each(visit)
  for index = 1, #own do
    visit(own[index])
  end
  for index = 1, #shared do
    visit(shared[index])
  end
end

---An ID like this one that no spot has.
---@param id string
---@return string
function MusicSpots.freeId(id)
  id = StrLower(id)
  local free, number = id, 1
  while MusicSpots.get(free) do
    number = number + 1
    free = StrFormat('%s %d', id, number)
  end
  return free
end

---@param spot S3maphoreMusicSpot
---@return nil
function MusicSpots.add(spot)
  own[#own + 1] = spot
  changed()
end

---@param id string
---@return nil
function MusicSpots.remove(id)
  local index = indexOf(own, id)
  if not index then return end
  TableRemove(own, index)
  changed()
end

---@param id string
---@param radius number
---@return nil
function MusicSpots.reach(id, radius)
  local index = indexOf(own, id)
  if not index then return end
  own[index].radius = radius
  changed()
end

---The next reach there is to choose, or nil at the end.
---@param radius number
---@param isMore boolean
---@return number?
function MusicSpots.nextReach(radius, isMore)
  local reaches = MusicSpots.Reaches
  if isMore then
    for index = 1, #reaches do
      if reaches[index] > radius then return reaches[index] end
    end
  else
    for index = #reaches, 1, -1 do
      if reaches[index] < radius then return reaches[index] end
    end
  end
end

---@param id string
---@param name string
---@return nil
function MusicSpots.rename(id, name)
  local index = indexOf(own, id)
  if index then own[index].name = name end
end

---Take in the spots that a playlist file has. Files that share one can each bring it along.
---@param values any
---@return nil
function MusicSpots.share(values)
  if type(values) ~= 'table' then error('spots must be a list', 0) end
  for index = 1, #values do
    local spot, isKnown = MusicSpots.read(values[index]), false
    for sharedIndex = 1, #shared do
      isKnown = isKnown or MusicSpots.isSame(shared[sharedIndex], spot)
    end
    if not isKnown then
      shared[#shared + 1] = spot
      changed()
    end
  end
end

---A number that is another one after a spot came, went or changed.
---@return integer
function MusicSpots.revision() return revision end

---What to place in OpenMW-CS for a place that reaches as far.
---@param radius number
---@return string recordId Of the marker to clone.
---@return number scale
function MusicSpots.asMarker(radius)
  local size = MarkerSizes[1]
  for index = 2, #MarkerSizes do
    if MarkerSizes[index].radius <= radius then size = MarkerSizes[index] end
  end
  return size.id, radius / size.radius
end

---@return S3maphoreMusicSpot[]? saved
function MusicSpots.save()
  if #own == 0 then return end
  local saved = {}
  for index = 1, #own do
    local copy = {}
    for key, value in next, own[index] do
      copy[key] = value
    end
    saved[index] = copy
  end
  return saved
end

---@param saved any
---@return nil
function MusicSpots.load(saved)
  own = {}
  changed()
  if type(saved) ~= 'table' then return end
  for index = 1, #saved do
    local ok, spot = pcall(MusicSpots.read, saved[index])
    if ok then
      own[#own + 1] = spot
    else
      LoadProblems.add(Text 'SavedGame', Text 'SpotUnusable', spot)
    end
  end
end

return MusicSpots
