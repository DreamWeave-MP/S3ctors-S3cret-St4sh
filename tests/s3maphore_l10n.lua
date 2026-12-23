---@omw-context none

---Every message the playlist window asks for is in the English file, none there goes unused, and no
---translation has one that English does not.

local StrFormat = string.format

-- Stock Luau has no files to read.
if not io then return end

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_l10n%.lua$' or '.'
local Package = StrFormat('%s/content/s3maphore/00 Core', root)

package.path = table.concat({
  StrFormat('%s/?.lua', Package),
  StrFormat('%s/tests/?.lua', root),
  package.path,
}, ';')

local L10n = require 'support.l10n'
local English = L10n.messages
package.loaded['openmw.core'] = { l10n = L10n.l10n }

---@param command string
---@return string[]
local function linesOf(command)
  local pipe, result = assert(io.popen(command)), {}
  for line in pipe:lines() do
    result[#result + 1] = line
  end
  pipe:close()
  return result
end

---@param path string
---@return string
local function read(path)
  local file = assert(io.open(path, 'rb'))
  local contents = file:read '*a'
  file:close()
  return contents
end

local scripts = {}
for _, path in
  ipairs(linesOf(StrFormat([[find '%s/scripts/s3/music' -name '*.lua' | sort]], Package)))
do
  scripts[#scripts + 1] = read(path)
end
local code = table.concat(scripts, '\n')

for key in code:gmatch 'Text%(?%s*\'([%w_]+)\'' do
  assert(English[key], StrFormat('there is no message %s', key))
end

-- The ones whose name is put together: by what is in the registry, and by lists in the code.
local built = {}
---@param key string
---@return nil
local function expect(key)
  assert(English[key], StrFormat('there is no message %s', key))
  built[key] = true
end

local Registry = require 'scripts.s3.music.playlistConditions.registry'
local Variants = {
  level = { '_absolute', '_relative' },
  objects = { '', '_Tileset' },
  patterns = { '', '_But' },
}
for _, spec in ipairs(Registry.ordered) do
  expect(StrFormat('Question_%s', spec.question))
  local whole = spec.valueType == 'boolean' or spec.kind == 'rule' and #spec.arguments == 0
  if not whole then expect(StrFormat('Condition_%s_Name', spec.id)) end

  for _, variant in ipairs(Variants[spec.arguments[1]] or { '' }) do
    expect(StrFormat('Condition_%s%s', spec.id, variant))
    -- A number has an opposite comparison instead.
    if spec.valueType ~= 'number' then expect(StrFormat('Condition_%s%s_Not', spec.id, variant)) end
  end
  for _, choice in ipairs(spec.choices or {}) do
    expect(StrFormat('%s_%s', spec.options, choice))
  end
end
for tier in next, require 'doc.playlistPriority' do
  expect(StrFormat('Tier_%s', tier))
end
for _, group in ipairs(require 'scripts.s3.music.settingList') do
  for _, setting in ipairs(group.settings) do
    expect(StrFormat('Setting_%s', setting.key))
    expect(StrFormat('Setting_%s_Help', setting.key))
  end
end

local Prefixes = {
  'Category_',
  'Compare_',
  'EnemyType_',
  'Field_',
  'Group_',
  'Level_',
  'ObjectType_',
  'Operator_',
  'PlaysDuring_',
  'Service_',
  'Stat_',
  'State_',
  'Status_',
  'Trigger_',
}
for key in next, English do
  local used = built[key] or code:find(StrFormat('\'%s\'', key), 1, true) ~= nil
  -- Two forms of a message that are chosen between by what there is to say.
  local stem = key:match '^(.-)AtLine$'
  used = used or stem ~= nil and code:find(StrFormat('\'%s\'', stem), 1, true) ~= nil
  for _, prefix in ipairs(Prefixes) do
    used = used or key:sub(1, #prefix) == prefix
  end
  assert(used, StrFormat('nothing asks for the message %s', key))
end

for _, path in ipairs(linesOf(StrFormat([[find '%s/l10n' -name '*.yaml' | sort]], Package))) do
  if not path:find('/en.yaml', 1, true) then
    local original = read((path:gsub('[^/]+$', 'en.yaml')))
    for key in StrFormat('\n%s', read(path)):gmatch '\n([%w_]+):' do
      assert(
        StrFormat('\n%s', original):find(StrFormat('\n%s:', key), 1, true),
        StrFormat('%s translates %s, which English does not have', path, key)
      )
    end
  end
end

print 'S3maphore l10n tests passed'
