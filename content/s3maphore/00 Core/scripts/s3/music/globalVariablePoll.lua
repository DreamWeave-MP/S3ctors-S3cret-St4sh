---@module 'doc.s3maphoreTypes'
---@omw-context global

---Looks at the global variables that players ask about, and tells them what changed.

local core = require 'openmw.core'
local world = require 'openmw.world'

local StrFormat, TableSort, ToNumber, next, pairs = string.format, table.sort, tonumber, next, pairs

-- In seconds of real time: a dialogue sets variables while the game is paused.
local Interval = 0.5

local GlobalVariablePoll = {}

---@type table<string, S3maphoreGlobalVariableWatch>
local watches = {}
local nextPoll = 0

---A variable holds a single-precision number, so 0.1 comes back as 0.10000000149. This is what the
---script that set it says. A large one has more digits than are kept here, and stays as it is.
---@param value number
---@return number
local function asWritten(value)
  if value % 1 == 0 or value >= 100000 or value <= -100000 then return value end
  return ToNumber(StrFormat('%.6g', value)) or value
end

---@param player openmw.GObject
---@return string[]
local function allNames(player)
  local names = {}
  -- The engine lists them, which `next` cannot.
  for name in pairs(world.mwscript.getGlobalVariables(player)) do
    names[#names + 1] = name
  end
  TableSort(names)
  return names
end

---@param request S3maphoreGlobalVariableRequest
---@return nil
function GlobalVariablePoll.request(request)
  local player = request.player
  if request.listNames then
    player:sendEvent('S3maphoreGlobalVariables', { names = allNames(player) })
  end

  local wanted = request.watch
  if not wanted then return end

  local watch = watches[player.id]
  if not watch then
    watch = { known = {}, names = {}, player = player }
    watches[player.id] = watch
  end
  for index = 1, #wanted do
    watch.names[#watch.names + 1] = wanted[index]
  end
  nextPoll = 0
end

---@param watch S3maphoreGlobalVariableWatch
---@return nil
local function poll(watch)
  local variables, known, names =
    world.mwscript.getGlobalVariables(watch.player), watch.known, watch.names

  ---@type S3maphoreGlobalVariableNews?
  local news
  for index = 1, #names do
    local name = names[index]
    local value = variables[name]
    if value ~= nil then
      value = asWritten(value)
      if known[name] ~= value then
        known[name] = value
        news = news or {}
        news.values = news.values or {}
        news.values[name] = value
      end
    elseif known[name] == nil then
      known[name] = false
      news = news or {}
      news.missing = news.missing or {}
      news.missing[#news.missing + 1] = name
    end
  end

  if news then watch.player:sendEvent('S3maphoreGlobalVariables', news) end
end

---Called every frame, paused or not.
---@return nil
function GlobalVariablePoll.update()
  if not next(watches) then return end

  local now = core.getRealTime()
  if now < nextPoll then return end
  nextPoll = now + Interval

  for _, watch in next, watches do
    poll(watch)
  end
end

return GlobalVariablePoll
