---@omw-context player

local I = require 'openmw.interfaces'
local core = require 'openmw.core'

local manifest = require 'scripts.h3.parity.manifest'

local GetRealTime = core.getRealTime

-- The game goes on loading and settling the scene for a moment after the first frame.
local StartSeconds = 2

---@type number?
local startAt
local started = false

return {
  engineHandlers = {
    ---@return nil
    onFrame = function()
      if started then return end

      local now = GetRealTime()
      startAt = startAt or now + StartSeconds
      if now < startAt then return end

      started = true

      local layouts = {}
      for index = 1, #manifest do
        local entry = manifest[index]
        if entry.status ~= 'not started' then layouts[#layouts + 1] = entry.layout end
      end

      I.H3UIParity.run { layouts = layouts }
    end,
  },
}
