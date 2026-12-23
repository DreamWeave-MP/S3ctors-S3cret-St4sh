---@omw-context none

local StateChangedFlags = {
  TOD = 1,
  MOVEMENT = 2,
  SPELL_SCHOOL = 4,
  STANCE = 8,
  PLACE = 16,
  SPEAKER = 32,
  GLOBAL = 64,
  NEARBY = 128,
  KILLS = 256,
  WORLD_MUSIC = 512,
}

return require('scripts.s3.music.util').makeReadOnly(StateChangedFlags, false, true)
