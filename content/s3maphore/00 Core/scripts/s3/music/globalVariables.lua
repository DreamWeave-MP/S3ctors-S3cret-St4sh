---@module 'doc.s3maphoreTypes'
---@omw-context player

---The global variables of MWScript that playlists ask about. Only a global script can read them, so
---that one is told which to look at, and says when one changes.

local core = require 'openmw.core'
local gameSelf = require 'openmw.self'

local StrLower, type = string.lower, type

local SendGlobalEvent = core.sendGlobalEvent

local GlobalVariables = {}

---@type table<string, true>
local watched = {}

---Those there are none of, and whether somebody asked for one since that was last looked into.
---@type table<string, true>
GlobalVariables.missing = {}
GlobalVariables.missingAsked = false

---@type string[]?
local names
local namesRequested = false

---Look at variables from now on. What they are is known a moment later.
---@param variableNames string[] In lower case.
---@return nil
function GlobalVariables.watch(variableNames)
  ---@type string[]?
  local request
  for index = 1, #variableNames do
    local name = variableNames[index]
    if not watched[name] then
      watched[name], request = true, request or {}
      request[#request + 1] = name
    elseif GlobalVariables.missing[name] then
      GlobalVariables.missingAsked = true
    end
  end

  if request then
    SendGlobalEvent('S3maphoreWatchGlobalVariables', { player = gameSelf.object, watch = request })
  end
end

---What is known of each variable, by its name in lower case. Asking for one nobody asked for yet
---starts looking at it.
---@type table<string, number>
GlobalVariables.values = setmetatable({}, {
  __index = function(values, name)
    if type(name) ~= 'string' then return end
    local lowerName = StrLower(name)
    if lowerName ~= name then return values[lowerName] end
    if not watched[name] then GlobalVariables.watch { name } end
  end,
})

---@param variableNames string[]
---@return nil
function GlobalVariables.addMissing(variableNames)
  for index = 1, #variableNames do
    GlobalVariables.missing[variableNames[index]] = true
  end
  GlobalVariables.missingAsked = true
end

---Every variable there is. Nil until the global script has said so, which the first call asks for.
---@return string[]?
function GlobalVariables.names()
  if not names and not namesRequested then
    namesRequested = true
    SendGlobalEvent('S3maphoreWatchGlobalVariables', { player = gameSelf.object, listNames = true })
  end
  return names
end

---@param allNames string[]
---@return nil
function GlobalVariables.setNames(allNames) names = allNames end

return GlobalVariables
