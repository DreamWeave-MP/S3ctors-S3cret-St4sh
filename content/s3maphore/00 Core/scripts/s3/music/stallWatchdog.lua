---@omw-context none

local STALL_SECONDS = 60

local watchedStage, watchedProgress, elapsed, reported = nil, nil, 0, false

--- Reports each stall once, after a stage has made no progress for STALL_SECONDS of unpaused time.
---@param dt number
---@param stage string? what S3maphore is waiting on, or nil when it waits on nothing
---@param progress integer any value that changes whenever the stage advances
---@return integer? stalledSeconds
return function(dt, stage, progress)
  if stage ~= watchedStage or progress ~= watchedProgress then
    watchedStage, watchedProgress, elapsed, reported = stage, progress, 0, false
    return
  end

  if not stage or reported then return end

  elapsed = elapsed + dt
  if elapsed < STALL_SECONDS then return end

  reported = true
  return STALL_SECONDS
end
