---@omw-context global

local world = require 'openmw.world'

local PauseTag = 'h3ui-parity'

-- The time scale to give back, while H3UIParityHold has time stopped.
---@type number?
local heldScale

---@return nil
local function release()
  if not heldScale then return end

  world.setSimulationTimeScale(heldScale)
  heldScale = nil
end

return {
  eventHandlers = {
    ---@return nil
    H3UIParityPause = function()
      world.pause(PauseTag)
      release()
    end,

    -- Keeps the scene still without pausing, so that the capture script can see the engine pause
    -- the world for a window of its own.
    ---@return nil
    H3UIParityHold = function()
      heldScale = heldScale or world.getSimulationTimeScale()
      world.setSimulationTimeScale(0)
      world.unpause(PauseTag)
    end,

    ---@return nil
    H3UIParityUnpause = function()
      world.unpause(PauseTag)
      release()
    end,
  },
}
