---@omw-context none

---@module 'support.openmw.vfs'

local userdata = require 'support.openmw.userdata'

---@param files? table<string, boolean>
---@return table
local function newVfs(files)
  files = files or {}
  return userdata.package('openmw.vfs', {
    fileExists = function(path) return files[path] == true end,
  })
end

return newVfs
