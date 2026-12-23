---@omw-context none

---Stands in for the record stores of openmw.types: every type has one, with the records it is given.

---@param recordsByType? table<string, (string|{ id: string, name: string })[]>
---@return table<string, table>
return function(recordsByType)
  recordsByType = recordsByType or {}
  return setmetatable({}, {
    __index = function(types, typeName)
      local records = {}
      for index, record in ipairs(recordsByType[typeName] or {}) do
        if type(record) == 'string' then record = { id = record } end
        records[index], records[record.id:lower()] = record, record
      end
      types[typeName] = { records = records }
      return types[typeName]
    end,
  })
end
