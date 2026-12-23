---@omw-context none

---@module 'support.openmw.storage'

local userdata = require 'support.openmw.userdata'

local Error, Next, StrFormat, ToString, Type = error, next, string.format, tostring, type

---@param value any
---@return any
local function copy(value)
  if Type(value) ~= 'table' then return value end
  local result = {}
  for key, item in Next, value do
    result[key] = copy(item)
  end
  return result
end

---@param initial? table<string, table> What each section holds to begin with.
---@return table storage
---@return table<string, table> data What each section holds now.
---@return string[] writes Each value set, as section.key=value.
local function newStorage(initial)
  local data, sections, writes = copy(initial or {}), {}, {}

  local function section(name)
    if Type(name) ~= 'string' then Error('a storage section needs a name', 2) end
    if sections[name] then return sections[name] end

    data[name] = data[name] or {}
    local values, subscribers = data[name], {}

    local telling = false
    local function refuseWhileTelling()
      if telling then Error('a subscriber cannot change the section it is told about', 3) end
    end
    local function changed(key)
      telling = true
      for index = 1, #subscribers do
        subscribers[index](name, key)
      end
      telling = false
    end

    sections[name] = userdata.package(StrFormat('the storage section %s', name), {
      asTable = function() return copy(values) end,
      get = function(_, key) return copy(values[key]) end,
      getCopy = function(_, key) return copy(values[key]) end,
      reset = function(_, replacement)
        refuseWhileTelling()
        for key in Next, values do
          values[key] = nil
        end
        for key, value in Next, replacement or {} do
          values[key] = copy(value)
        end
        changed(nil)
      end,
      set = function(_, key, value)
        refuseWhileTelling()
        writes[#writes + 1] = StrFormat('%s.%s=%s', name, key, ToString(value))
        values[key] = copy(value)
        changed(key)
      end,
      subscribe = function(_, callback) subscribers[#subscribers + 1] = callback end,
    })

    return sections[name]
  end

  return userdata.package('openmw.storage', { playerSection = section }), data, writes
end

return newStorage
