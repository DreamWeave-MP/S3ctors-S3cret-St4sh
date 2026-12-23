---@omw-context none

---@module 'support.openmw.async'

local userdata = require 'support.openmw.userdata'

local Error, Type = error, type

---@type OpenMWStandIn.UserdataType
local CallbackType = {
  names = { luau = 'openmw.async.Callback', luajit = 'LuaUtil::Callback' },
  get = function() end,
  operators = { __call = function(callback, ...) return userdata.payload(callback).run(...) end },
}

---@return table async
---@return { due: function[], run: fun() } timers Real time does not pass here: `run` runs what is due.
local function newAsync()
  local timers = { due = {} }

  function timers.run()
    while #timers.due > 0 do
      local due = timers.due
      timers.due = {}
      for index = 1, #due do
        due[index]()
      end
    end
  end

  local function timer(_, delay, callback)
    if Type(delay) ~= 'number' or Type(callback) ~= 'function' then
      Error('a timer needs a delay and a function', 2)
    end
    timers.due[#timers.due + 1] = callback
  end

  local async = userdata.package('openmw.async', {
    callback = function(_, run)
      if Type(run) ~= 'function' then Error('async:callback needs a function', 2) end
      return userdata.create(CallbackType, { run = run })
    end,
    newUnsavableGameTimer = timer,
    newUnsavableSimulationTimer = timer,
  })

  return async, timers
end

return newAsync
