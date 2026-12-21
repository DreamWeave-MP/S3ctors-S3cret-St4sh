---@omw-context none

local StrFormat, TableConcat = string.format, table.concat

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_parity_autostart%.lua$' or '.'

package.path = StrFormat('%s/content/h3lp_yours3lf/?.lua;%s', root, package.path)

local now = 100
local runs = {}

package.preload['openmw.core'] = function()
  return { getRealTime = function() return now end }
end
package.preload['openmw.interfaces'] = function()
  return { H3UIParity = { run = function(options) runs[#runs + 1] = options end } }
end

local manifest = require 'scripts.h3.parity.manifest'
local onFrame = require('scripts.h3.parity.autostart').engineHandlers.onFrame

local function testWaitsForTheSceneToSettle()
  onFrame()
  now = now + 1.9
  onFrame()

  assert(#runs == 0)
end

local function testStartsOneRunOverEveryLayoutWithAFixture()
  now = now + 0.2
  onFrame()

  assert(#runs == 1)

  local expected = {}
  for index = 1, #manifest do
    local entry = manifest[index]
    if entry.status ~= 'not started' then expected[#expected + 1] = entry.layout end
  end

  assert(#expected == 12)
  assert(TableConcat(runs[1].layouts, '|') == TableConcat(expected, '|'))

  now = now + 60
  onFrame()
  onFrame()
  assert(#runs == 1)
end

testWaitsForTheSceneToSettle()
testStartsOneRunOverEveryLayoutWithAFixture()

print 'H3UI parity autostart tests passed'
