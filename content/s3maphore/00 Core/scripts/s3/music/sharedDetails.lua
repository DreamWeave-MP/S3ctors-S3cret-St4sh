---@module 'doc.s3maphoreTypes'
---@omw-context player

---Names and credits inside a playlist file, as a comment at its end. That way one text is all there
---is to share.

local StrFormat, StrMatch = string.format, string.match

local SharedDetails = {}

---@param lua string
---@param yaml string
---@return string
function SharedDetails.add(lua, yaml)
  return StrFormat('%s\n--[==[ Names and credits\n%s\n]==]\n', lua, yaml)
end

---@param code string A playlist file.
---@return string? yaml
function SharedDetails.find(code)
  return StrMatch(code, '%-%-%[==%[ Names and credits\r?\n(.-)%]==%]%s*$')
end

return SharedDetails
