---@omw-context none

local StrFind, StrFormat = string.find, string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_settings%.lua$' or '.'

package.path = table.concat({
  StrFormat('%s/content/h3lp_yours3lf/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  package.path,
}, ';')

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error(StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual)), 2)
  end
end

local interfaces = {}
package.preload['openmw.interfaces'] = function() return interfaces end

local description = require 'scripts.h3.settingsPage.description'

---@return table script What the settings script returns to the engine.
local function load()
  package.loaded['scripts.omw.music.settings'] = nil
  return require 'scripts.omw.music.settings'
end

local function testThePageIsRegisteredOnceEveryScriptHasLoaded()
  local registered = {}
  interfaces.H3UI = nil
  local script = load()
  assertEqual(#registered, 0, 'nothing is registered while the engine\'s scripts load')

  interfaces.H3UI = {
    registerSettingsPage = function(options) registered[#registered + 1] = options end,
  }
  script.engineHandlers.onFrame()
  script.engineHandlers.onFrame()
  assertEqual(#registered, 1, 'the page is registered on the first frame, once')

  local page = registered[1]
  assertEqual(page.key, 'S3Music', 'under the key its groups always had')
  assertEqual(page.l10n, 'S3Music', 'in S3maphore\'s context')
  assertEqual(page.enginePage, nil, 'and drawn by H3UI alone')
  assertEqual(#page.groups, 2, 'with both groups')
end

local function testTheGroupsKeepTheirSectionsKeysAndDefaults()
  local page
  interfaces.H3UI = { registerSettingsPage = function(options) page = options end }
  load().engineHandlers.onFrame()

  local music = description.describe(page.groups[1])
  local silence = description.describe(page.groups[2])
  assertEqual(music.key, 'SettingsS3Music', 'the music section')
  assertEqual(silence.key, 'SettingsS3MusicSilenceConfig', 'the silence section')
  assertEqual(music.permanentStorage, true, 'kept between games')
  assertEqual(#music.fields, 14, 'every music setting')
  assertEqual(#silence.fields, 6, 'every silence setting')

  local defaults = {
    DebugEnable = false,
    MusicEnabled = true,
    BattleEnabled = true,
    ExploreEnabled = true,
    ScanAdjacentExteriorCells = true,
    BannerEnabled = false,
    ForceFinishTrack = true,
    ForcePlaylistChangeOnFriendlyExteriorTransition = false,
    ForcePlaylistChangeOnHostileExteriorTransition = true,
    ForcePlaylistChangeOnOverworldTransition = false,
    FadeOutDuration = 1.0,
    PlayerTargetedCombatOnly = true,
    CombatHealthThreshold = 0.0,
    CombatLevelGap = 0,
  }
  for key, default in next, defaults do
    assert(music.byKey[key], StrFormat('the music group has no %s', key))
    assertEqual(music.byKey[key].default, default, StrFormat('the default of %s', key))
  end

  local silenceDefaults = {
    GlobalSilenceToggle = true,
    GlobalSilenceChance = 0.15,
    ExploreSilenceMin = 0,
    ExploreSilenceMax = 120,
    BattleSilenceMin = 0,
    BattleSilenceMax = 120,
  }
  for key, default in next, silenceDefaults do
    assert(silence.byKey[key], StrFormat('the silence group has no %s', key))
    assertEqual(silence.byKey[key].default, default, StrFormat('the default of %s', key))
  end

  local engine = description.engineGroup(music, page.key, 0)
  assertEqual(engine.settings[11].key, 'FadeOutDuration', 'the engine is given the same fields')
  assertEqual(engine.settings[11].argument.max, 30, 'with the same limits')
  assertEqual(engine.settings[14].argument.integer, true, 'and whole numbers where they were')
end

local function testSilencesLeanOnTheirSwitchAndOnEachOther()
  local page
  interfaces.H3UI = { registerSettingsPage = function(options) page = options end }
  load().engineHandlers.onFrame()
  local silence = description.describe(page.groups[2])

  local values = {
    GlobalSilenceToggle = false,
    ExploreSilenceMin = 10,
    ExploreSilenceMax = 30,
    BattleSilenceMin = 5,
    BattleSilenceMax = 8,
  }
  local function read(key) return values[key] end

  for _, key in
    next,
    {
      'GlobalSilenceChance',
      'ExploreSilenceMin',
      'ExploreSilenceMax',
      'BattleSilenceMin',
      'BattleSilenceMax',
    }
  do
    assertEqual(
      description.enabled(silence.byKey[key], read),
      false,
      StrFormat('%s is off with silence', key)
    )
  end
  assertEqual(
    description.enabled(silence.byKey.GlobalSilenceToggle, read),
    true,
    'the switch is not'
  )

  local _, exploreMinMax = description.limits(silence.byKey.ExploreSilenceMin, read)
  assertEqual(exploreMinMax, 29, 'the shortest explore silence stays under the longest')
  assertEqual(
    description.limits(silence.byKey.ExploreSilenceMax, read),
    11,
    'and the longest over it'
  )
  local _, battleMinMax = description.limits(silence.byKey.BattleSilenceMin, read)
  assertEqual(battleMinMax, 7, 'the same for battle')
  assertEqual(description.limits(silence.byKey.BattleSilenceMax, read), 6, 'both ways')

  values.ExploreSilenceMax = 500
  _, exploreMinMax = description.limits(silence.byKey.ExploreSilenceMin, read)
  assertEqual(exploreMinMax, 119, 'the shortest explore silence keeps its own limit')
end

local function testAMissingH3lpYours3lfIsSaidAloud()
  interfaces.H3UI = nil
  local script = load()

  local ok, problem = pcall(script.engineHandlers.onFrame)
  assertEqual(ok, false, 'the first frame without H3lp Yours3lf fails')
  assert(StrFind(problem, 'S3maphore needs H3lp Yours3lf', 1, true), problem)
  assert(StrFind(problem, 'plays no music', 1, true), problem)

  assertEqual(pcall(script.engineHandlers.onFrame), true, 'and says so once, not every frame')

  -- One that cannot register a settings page is too old.
  interfaces.H3UI = {}
  ok, problem = pcall(load().engineHandlers.onFrame)
  assertEqual(ok, false, 'an H3lp Yours3lf without settings pages fails the same way')
  assert(StrFind(problem, 'found one too old', 1, true), problem)
end

testThePageIsRegisteredOnceEveryScriptHasLoaded()
testTheGroupsKeepTheirSectionsKeysAndDefaults()
testSilencesLeanOnTheirSwitchAndOnEachOther()
testAMissingH3lpYours3lfIsSaidAloud()

print 'S3maphore settings tests passed'
