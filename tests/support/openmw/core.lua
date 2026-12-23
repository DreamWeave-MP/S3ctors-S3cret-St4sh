---@omw-context none

---@module 'support.openmw.core'

local userdata = require 'support.openmw.userdata'

local Error, Next, StrFormat, ToString, Type = error, next, string.format, tostring, type

---@class OpenMWStandIn.CoreOptions
---@field contentFiles? table<string, boolean>
---@field gmst? table<string, any>
---@field l10n? table<string, table<string, string>>|fun(context: string): fun(key: string, arguments?: table): string
---@field members? table Anything else the package has in this test.

---@param options? OpenMWStandIn.CoreOptions
---@return table
local function newCore(options)
  options = options or {}
  local contentFiles, gmst, l10n =
    options.contentFiles or {}, options.gmst or {}, options.l10n or {}

  local members = {
    contentFiles = userdata.package('openmw.core.contentFiles', {
      has = function(name) return contentFiles[name] == true end,
    }),
    getGMST = function(name)
      local value = gmst[name]
      if value == nil then
        Error(StrFormat('the stand-in has no game setting %s', ToString(name)), 2)
      end
      return value
    end,
    l10n = function(context)
      if Type(l10n) == 'function' then return l10n(context) end
      local messages = l10n[context]
      if not messages then
        Error(StrFormat('the stand-in has no messages for %s', ToString(context)), 2)
      end
      return function(key)
        return messages[key]
          or Error(StrFormat('the stand-in has no message %s:%s', context, ToString(key)), 2)
      end
    end,
  }
  for key, value in Next, options.members or {} do
    members[key] = value
  end

  return userdata.package('openmw.core', members)
end

return newCore
