---@module 'doc.s3maphoreTypes'
---@omw-context player

---What a rule has to know before it is asked for the first time, such as which objects to look for.
---Each is called with the arguments of its rule whenever a condition that has it is compiled.

---What rules about nearby objects need, which is not loaded without one.
---@return table<string, fun(...: any)>
local function nearby() return require 'scripts.s3.music.nearby.prepare' end

---@type table<string, fun(...: any)>
return {
  globalVariable = function(variables)
    local names = {}
    for index = 1, #variables do
      names[index] = variables[index].name
    end
    require('scripts.s3.music.globalVariables').watch(names)
  end,
  killCount = function() require('scripts.s3.music.killCountWatcher').watch() end,
  nearObject = function(objects) nearby().nearObject(objects) end,
  nearObjectMatch = function(patterns) nearby().nearObjectMatch(patterns) end,
  tilesetShare = function(objects) nearby().tilesetShare(objects) end,
}
