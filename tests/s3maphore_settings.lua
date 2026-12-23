---@omw-context none

---The menu script gives settings and keys their first values, and leaves alone what the player chose.

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_settings%.lua$' or '.'
package.path = table.concat({
  string.format('%s/content/s3maphore/00 Core/?.lua', root),
  string.format('%s/?.lua', root),
  package.path,
}, ';')

local StrFormat = string.format

---@param actual any
---@param expected any
---@param message string
---@return nil
local function assertEqual(actual, expected, message)
  assert(
    actual == expected,
    StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual))
  )
end

local sections, triggers = {}, {}

---@param name string
---@return table
local function section(name)
  sections[name] = sections[name] or {}
  local values = sections[name]
  return {
    get = function(_, key) return values[key] end,
    set = function(_, key, value) values[key] = value end,
  }
end

package.preload['openmw.storage'] = function() return { playerSection = section } end
package.preload['openmw.input'] = function()
  return {
    KEY = { F6 = 63, F7 = 64, F8 = 65 },
    registerTrigger = function(trigger) triggers[trigger.key] = trigger end,
    triggers = triggers,
  }
end

---Start the game again, with what it stored before.
---@return nil
local function start()
  package.loaded['scripts.omw.music.settings'] = nil
  require 'scripts.omw.music.settings'
end

local OpenKey, OpenButton = 'S3maphoreOpenPlaylists.keyboard', 'S3maphoreOpenPlaylists.controller'

start()
local music, silence = sections.SettingsS3Music, sections.SettingsS3MusicSilenceConfig
local bindings = sections.OMWInputBindings
assertEqual(music.MusicEnabled, true, 'music plays at first')
assertEqual(music.BannerEnabled, false, 'a setting that is off is set too')
assertEqual(silence.GlobalSilenceChance, 0.15, 'and so is what is in the other section')
assertEqual(bindings[OpenKey].button, 63, 'F6 opens the window')
assertEqual(bindings['S3maphoreSkipSong.keyboard'].device, 'keyboard', 'keys know their device')
assertEqual(bindings[OpenButton], nil, 'no controller button is taken')
assert(triggers.S3maphorePreviousSong, 'the triggers are there')

music.MusicEnabled = false
bindings['S3maphoreSkipSong.keyboard'] = { key = 'S3maphoreSkipSong', type = 'trigger' }
bindings[OpenKey] = { key = 'S3maphoreOpenPlaylists', type = 'trigger' }
bindings[OpenButton] =
  { button = 4, device = 'controller', key = 'S3maphoreOpenPlaylists', type = 'trigger' }
start()
assertEqual(music.MusicEnabled, false, 'what the player chose stays')
assertEqual(bindings['S3maphoreSkipSong.keyboard'].button, nil, 'an emptied key stays empty')
assertEqual(bindings[OpenKey].button, nil, 'also the one of the window, which has a button')

bindings[OpenButton] = nil
start()
assertEqual(bindings[OpenKey].button, 63, 'without either, the window gets its key back')

print 'S3maphore settings tests passed'
