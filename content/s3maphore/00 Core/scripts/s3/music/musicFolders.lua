---@module 'doc.s3maphoreTypes'
---@omw-context player

---The folders right in a music folder, each with every song that is anywhere below it.

local vfs = require 'openmw.vfs'

local musicUtil = require 'scripts.s3.music.util'

local StrFormat, StrMatch, StrSub = string.format, string.match, string.sub

---@param root string With a slash at the end.
---@return S3maphoreMusicFolder[] folders In order of name.
---@return string[] loose The songs in none of them.
return function(root)
  local folders, byName, loose = {}, {}, {}

  for path in vfs.pathsWithPrefix(root) do
    local isTrack = musicUtil.isTrack(path)
    local name = StrMatch(StrSub(path, #root + 1), '^([^/]+)/')

    -- A hidden file only keeps its folder there.
    if name and not StrMatch(path, '/%.[^/]*$') then
      local folder = byName[name]
      if not folder then
        folder = { name = name, path = StrFormat('%s%s/', root, name), tracks = {} }
        byName[name], folders[#folders + 1] = folder, folder
      end
      if isTrack then folder.tracks[#folder.tracks + 1] = path end
    elseif not name and isTrack then
      loose[#loose + 1] = path
    end
  end

  return folders, loose
end
