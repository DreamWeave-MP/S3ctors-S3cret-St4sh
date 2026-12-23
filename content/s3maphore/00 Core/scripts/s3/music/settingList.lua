---@module 'doc.s3maphoreTypes'
---@omw-context menu|player

---Every setting S3maphore has, in the groups the playlist window shows them in: where it is stored,
---what it is until the player changes it, and what it can be. Its texts are the messages
---Setting_<key> and Setting_<key>_Help.

---@type S3maphoreSettingGroup[]
return {
  {
    name = 'SettingsMusic',
    section = 'SettingsS3Music',
    settings = {
      { key = 'MusicEnabled', default = true },
      { key = 'ExploreEnabled', default = true },
      { key = 'BattleEnabled', default = true },
      { key = 'StingersEnabled', default = true },
      { key = 'BannerEnabled', default = false },
      { key = 'FadeOutDuration', default = 1, max = 30, step = 0.5 },
      { key = 'ScanAdjacentExteriorCells', default = true },
      { key = 'DebugEnable', default = false },
    },
  },
  {
    name = 'SettingsChanges',
    section = 'SettingsS3Music',
    settings = {
      { key = 'ForceFinishTrack', default = true },
      {
        key = 'ForcePlaylistChangeOnOverworldTransition',
        default = false,
        needs = 'ForceFinishTrack',
      },
      {
        key = 'ForcePlaylistChangeOnHostileExteriorTransition',
        default = true,
        needs = 'ForceFinishTrack',
      },
      {
        key = 'ForcePlaylistChangeOnFriendlyExteriorTransition',
        default = false,
        needs = 'ForceFinishTrack',
      },
    },
  },
  {
    name = 'SettingsCombat',
    section = 'SettingsS3Music',
    settings = {
      { key = 'PlayerTargetedCombatOnly', default = true },
      { key = 'CombatHealthThreshold', default = 0, isShare = true, max = 100, step = 5 },
      { key = 'CombatLevelGap', default = 0, isWhole = true, max = 1000, step = 1 },
    },
  },
  {
    name = 'SettingsSilence',
    section = 'SettingsS3MusicSilenceConfig',
    settings = {
      { key = 'GlobalSilenceToggle', default = true },
      {
        key = 'GlobalSilenceChance',
        default = 0.15,
        isShare = true,
        max = 100,
        step = 5,
        needs = 'GlobalSilenceToggle',
      },
      {
        key = 'ExploreSilenceMin',
        default = 0,
        isWhole = true,
        step = 5,
        longest = 'ExploreSilenceMax',
        needs = 'GlobalSilenceToggle',
      },
      {
        key = 'ExploreSilenceMax',
        default = 120,
        isWhole = true,
        step = 5,
        shortest = 'ExploreSilenceMin',
        needs = 'GlobalSilenceToggle',
      },
      {
        key = 'BattleSilenceMin',
        default = 0,
        isWhole = true,
        step = 5,
        longest = 'BattleSilenceMax',
        needs = 'GlobalSilenceToggle',
      },
      {
        key = 'BattleSilenceMax',
        default = 120,
        isWhole = true,
        step = 5,
        shortest = 'BattleSilenceMin',
        needs = 'GlobalSilenceToggle',
      },
    },
  },
}
