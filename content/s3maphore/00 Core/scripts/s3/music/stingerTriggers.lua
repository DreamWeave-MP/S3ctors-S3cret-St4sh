---@module 'doc.s3maphoreTypes'
---@omw-context none

---What can set off a stinger, and what a playlist that is one may say about it.

local MathHuge, StrFind, StrFormat, StrGsub, StrLower, ToString, error, next, type =
  math.huge, string.find, string.format, string.gsub, string.lower, tostring, error, next, type

local StingerTriggers = {}

---The triggers that S3maphore sets off by itself, in the order the playlist window offers them.
---@type S3maphoreStingerTrigger[]
StingerTriggers.known = {
  'discovery',
  'levelUp',
  'questStarted',
  'questCompleted',
  'combatWon',
  'bounty',
  'promotion',
}

---@type table<string, string>
local known = {}
for index = 1, #StingerTriggers.known do
  known[StrLower(StingerTriggers.known[index])] = StingerTriggers.known[index]
end

---@type S3maphoreStingerMode[]
StingerTriggers.modes = { 'overlay', 'replace' }

---Seconds before the same trigger can set off another stinger, unless the last one says otherwise.
StingerTriggers.DefaultCooldown = 10

-- For a stinger that says no priority.
local DefaultPriority = 500

---Whether S3maphore sets a trigger off by itself.
---@param trigger string
---@return boolean
function StingerTriggers.isKnown(trigger) return known[StrLower(trigger)] ~= nil end

---The one way to write a trigger. Folders are always in lower case, and one of a known name can have
---spaces, dashes or underscores in it.
---@param trigger string
---@return string
function StingerTriggers.canonical(trigger)
  local name = StrLower(trigger)
  return known[(StrGsub(name, '[%s_%-]', ''))] or name
end

---@param playlist S3maphorePlaylist
---@param reason string
---@return nil
local function reject(playlist, reason)
  error(StrFormat('Can not register playlist %s: %s', ToString(playlist.id), reason), 0)
end

---Check what a playlist says about being a stinger, and fill in what it leaves out.
---@param playlist S3maphorePlaylist
---@return nil
function StingerTriggers.complete(playlist)
  local trigger, options = playlist.trigger, playlist.stinger
  if trigger == nil then
    if options ~= nil then reject(playlist, '\'stinger\' is only for one with a \'trigger\'') end
    return
  end
  if type(trigger) ~= 'string' or not StrFind(trigger, '%S') then
    reject(playlist, '\'trigger\' must be the name of a trigger')
  end

  if options == nil then options = {} end
  if type(options) ~= 'table' then return reject(playlist, '\'stinger\' must be a table') end
  for key in next, options do
    if key ~= 'mode' and key ~= 'cooldown' then
      reject(playlist, StrFormat('\'stinger\' has nothing called %s', ToString(key)))
    end
  end

  local mode, cooldown = options.mode or 'overlay', options.cooldown
  if mode ~= 'overlay' and mode ~= 'replace' then
    reject(playlist, '\'mode\' of a stinger must be \'overlay\' or \'replace\'')
  end
  if
    cooldown ~= nil
    and (type(cooldown) ~= 'number' or not (cooldown >= 0 and cooldown < MathHuge))
  then
    reject(playlist, '\'cooldown\' of a stinger must be a number of seconds')
  end
  if playlist.fallback then reject(playlist, 'a stinger cannot have a \'fallback\'') end

  playlist.trigger = StingerTriggers.canonical(trigger)
  playlist.stinger = { cooldown = cooldown, mode = mode }
  playlist.priority = playlist.priority or DefaultPriority
end

return StingerTriggers
