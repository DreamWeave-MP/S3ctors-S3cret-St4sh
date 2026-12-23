---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_layout_golden%.lua$' or '.'

package.path =
  StrFormat('%s/content/h3lp_yours3lf/?.lua;%s/tests/?.lua;%s', root, root, package.path)

local decode = require 'support.json'
local encode = require 'scripts.h3.layout.encode'
local fixtures = require 'support.layoutFixtures'
local golden = require 'support.golden'
local validate = require 'scripts.h3.layout.validate'

local Regenerate = 'luajit tests/support/exportLayout.lua --golden'

-- Every fixture still resolves to the bytes that were kept, and those are a valid document that
-- comes through reading and writing unchanged.
local function testGoldens(theme)
  local export = fixtures.start(theme)
  for index = 1, #fixtures.names do
    local name = fixtures.names[index]
    local kept = golden.read(theme, name)
    assert(kept, StrFormat('%s is missing: run %s', golden.path(theme, name), Regenerate))
    assert(
      export(name) == kept,
      StrFormat(
        '%s is out of date: run %s and read what changed',
        golden.path(theme, name),
        Regenerate
      )
    )

    local document = validate(decode(kept))
    assert(document.theme == theme)
    assert(encode(document) == kept, StrFormat('%s does not survive a round trip', name))
  end
end

-- The order fixtures are built in does not show in what they export.
local function testFixturesDoNotDependOnEachOther()
  for index = #fixtures.names, #fixtures.names - 3, -1 do
    local name = fixtures.names[index]
    assert(fixtures.start 'morrowind'(name) == golden.read('morrowind', name), name)
  end
end

-- A texture made past the recorder could not be exported. Stock Luau has no files to search; the
-- source is the same, so once is enough.
local function testTexturesAreMadeInOnePlace()
  if not io then return end

  local pipe = assert(
    io.popen(
      StrFormat(
        'cd "%s" && grep -rlE "ui\\.texture([^s]|$)" --include="*.lua" content/h3lp_yours3lf/scripts/h3',
        root
      )
    )
  )
  local found = pipe:read '*a'
  pipe:close()
  assert(found == 'content/h3lp_yours3lf/scripts/h3/ui/textures.lua\n', found)
end

for index = 1, #fixtures.themes do
  testGoldens(fixtures.themes[index])
end
testFixturesDoNotDependOnEachOther()
testTexturesAreMadeInOnePlace()

print 'H3UI golden layout tests passed'
