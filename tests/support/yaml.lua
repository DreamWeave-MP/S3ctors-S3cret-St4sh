---@omw-context none

---Reads back what S3maphore writes as a metadata file: sections, names, and fields of text or numbers.

---@param text string
---@return any
local function value(text)
  if text:sub(1, 1) ~= '"' then return assert(tonumber(text), text) end
  return assert(loadstring('return ' .. text))()
end

return {
  ---@param text string
  ---@return table
  decode = function(text)
    local result, section, item = {}, nil, nil
    for line in text:gmatch '[^\n]+' do
      local field, given = line:match '^    (%w+): (.+)$'
      local name = line:match '^  (".*"):$'
      if field then
        item[field] = value(given)
      elseif name then
        item = {}
        section[value(name)] = item
      else
        section = {}
        result[assert(line:match '^(%w+):$', line)] = section
      end
    end
    return result
  end,
}
