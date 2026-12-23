---@omw-context menu

local I = require 'openmw.interfaces'

-- S3maphore's settings, described once. H3lp Yours3lf registers each group with the engine, which
-- owns the defaults, and draws the page.
local MusicSettings = {
  {
    key = 'DebugEnable',
    kind = 'toggle',
    name = 'DebugEnabled',
    description = 'DebugEnabledDescription',
    default = false,
  },
  {
    key = 'MusicEnabled',
    kind = 'toggle',
    name = 'MusicEnabled',
    description = 'MusicEnabledDescription',
    default = true,
  },
  {
    key = 'BattleEnabled',
    kind = 'toggle',
    name = 'BattleEnabled',
    description = 'BattleEnabledDescription',
    default = true,
  },
  {
    key = 'ExploreEnabled',
    kind = 'toggle',
    name = 'ExploreEnabled',
    description = 'ExploreEnabledDescription',
    default = true,
  },
  {
    key = 'ScanAdjacentExteriorCells',
    kind = 'toggle',
    name = 'ScanAdjacentExteriorCells',
    description = 'ScanAdjacentExteriorCellsDescription',
    default = true,
  },
  {
    key = 'BannerEnabled',
    kind = 'toggle',
    name = 'BannerEnabled',
    description = 'BannerEnabledDescription',
    default = false,
  },
  {
    key = 'ForceFinishTrack',
    kind = 'toggle',
    name = 'NoInterrupt',
    description = 'NoInterruptDescription',
    default = true,
  },
  {
    key = 'ForcePlaylistChangeOnFriendlyExteriorTransition',
    kind = 'toggle',
    name = 'ForcePlaylistChangeOnFriendlyExteriorTransition',
    description = 'ForcePlaylistChangeOnFriendlyExteriorTransitionDescription',
    default = false,
  },
  {
    key = 'ForcePlaylistChangeOnHostileExteriorTransition',
    kind = 'toggle',
    name = 'ForcePlaylistChangeOnHostileExteriorTransition',
    description = 'ForcePlaylistChangeOnHostileExteriorTransitionDescription',
    default = true,
  },
  {
    key = 'ForcePlaylistChangeOnOverworldTransition',
    kind = 'toggle',
    name = 'ForcePlaylistChangeOnOverworldTransition',
    description = 'ForcePlaylistChangeOnOverworldTransitionDescription',
    default = false,
  },
  {
    key = 'FadeOutDuration',
    kind = 'numberInput',
    name = 'FadeOutDuration',
    description = 'FadeOutDurationDescription',
    default = 1.0,
    min = 0.0,
    max = 30.0,
  },
  {
    key = 'PlayerTargetedCombatOnly',
    kind = 'toggle',
    name = 'PlayerTargetedCombatOnly',
    description = 'PlayerTargetedCombatOnlyDescription',
    default = true,
  },
  {
    key = 'CombatHealthThreshold',
    kind = 'numberInput',
    name = 'CombatHealthThreshold',
    description = 'CombatHealthThresholdDescription',
    default = 0.0,
    min = 0.0,
    max = 1.0,
  },
  {
    key = 'CombatLevelGap',
    kind = 'numberInput',
    name = 'CombatLevelGap',
    description = 'CombatLevelGapDescription',
    default = 0,
    min = 0,
    max = 1000,
    integer = true,
  },
}

-- A silence can be switched off as a whole, and each shortest silence stays under its longest.
local SilenceSettings = {
  {
    key = 'GlobalSilenceToggle',
    kind = 'toggle',
    name = 'GlobalSilenceToggle',
    description = 'GlobalSilenceToggleDesc',
    default = true,
  },
  {
    key = 'GlobalSilenceChance',
    kind = 'numberInput',
    name = 'GlobalSilenceChanceName',
    description = 'GlobalSilenceChanceDesc',
    default = 0.15,
    min = 0.0,
    max = 1.0,
    enabledBy = 'GlobalSilenceToggle',
  },
  {
    key = 'ExploreSilenceMin',
    kind = 'numberInput',
    name = 'ExploreSilenceMinDuration',
    description = 'ExploreSilenceMinDesc',
    default = 0,
    min = 0,
    max = 119,
    integer = true,
    enabledBy = 'GlobalSilenceToggle',
    maxFrom = { key = 'ExploreSilenceMax', offset = -1 },
  },
  {
    key = 'ExploreSilenceMax',
    kind = 'numberInput',
    name = 'ExploreSilenceMaxDuration',
    description = 'ExploreSilenceMaxDesc',
    default = 120,
    min = 0,
    integer = true,
    enabledBy = 'GlobalSilenceToggle',
    minFrom = { key = 'ExploreSilenceMin', offset = 1 },
  },
  {
    key = 'BattleSilenceMin',
    kind = 'numberInput',
    name = 'BattleSilenceMinDuration',
    description = 'BattleSilenceMinDesc',
    default = 0,
    min = 0,
    integer = true,
    enabledBy = 'GlobalSilenceToggle',
    maxFrom = { key = 'BattleSilenceMax', offset = -1 },
  },
  {
    key = 'BattleSilenceMax',
    kind = 'numberInput',
    name = 'BattleSilenceMaxDuration',
    description = 'BattleSilenceMaxDesc',
    default = 120,
    min = 0,
    integer = true,
    enabledBy = 'GlobalSilenceToggle',
    minFrom = { key = 'BattleSilenceMin', offset = 1 },
  },
}

---@return nil
local function register()
  I.H3UI.registerSettingsPage {
    key = 'S3Music',
    l10n = 'S3Music',
    name = 'Music',
    description = 'settingsPageDescription',
    searchHints = 'S3maphore music playlist battle explore silence fade',
    groups = {
      { key = 'SettingsS3Music', l10n = 'S3Music', name = 'musicSettings', fields = MusicSettings },
      {
        key = 'SettingsS3MusicSilenceConfig',
        l10n = 'S3Music',
        name = 'SilenceConfiguration',
        fields = SilenceSettings,
      },
    },
  }
end

local MissingH3 = table.concat({
  'S3maphore needs H3lp Yours3lf for its settings, and did not find it or found one too old.',
  'Without it S3maphore has no settings and plays no music.',
  'Install or update H3lp Yours3lf and enable H3lp Yours3lf.esp.',
}, ' ')

-- This file takes the place of the engine's own music settings script, and the engine's scripts
-- load before any mod's: H3lp Yours3lf is not there yet. By the first frame every script is.
local registered = false

return {
  engineHandlers = {
    ---@return nil
    onFrame = function()
      if registered then return end
      registered = true

      if not (I.H3UI and I.H3UI.registerSettingsPage) then error(MissingH3, 0) end

      register()
    end,
  },
}
