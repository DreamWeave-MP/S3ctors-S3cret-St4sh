---
title: A Settings Page
weight: 20
description: A complete small mod whose settings are written once, drawn by H3UI and read by a player script.
extra:
  kind: example
---

Hourly Chime tells the player when a new hour begins. The whole mod is the four files below; copy them into a folder of their own and it runs.

What each option does is in [Settings a mod describes once](@/h3lp_yours3lf/docs/api/interfaces/h3ui.md#settings-a-mod-describes-once).

## The scripts

```text
# HourlyChime.omwscripts
MENU: scripts/hourly_chime/menu.lua
PLAYER: scripts/hourly_chime/player.lua
```

Put it after H3lp Yours3lf in the load order, so that `I.H3UI` exists when the menu script starts.

## The settings

```lua
-- scripts/hourly_chime/menu.lua
---@omw-context menu

local I = require 'openmw.interfaces'

I.H3UI.registerSettingsPage {
  key = 'HourlyChime',
  l10n = 'HourlyChime',
  name = 'page_name',
  searchHints = 'hourly chime clock time',
  groups = {
    {
      key = 'SettingsHourlyChime',
      l10n = 'HourlyChime',
      name = 'page_name',
      description = 'page_about',
      fields = {
        { key = 'enabled', kind = 'toggle', name = 'enabled', default = true },
        {
          key = 'every',
          kind = 'numberInput',
          name = 'every',
          description = 'every_about',
          default = 1,
          min = 1,
          max = 12,
          integer = true,
          enabledBy = 'enabled',
        },
        {
          key = 'clock',
          kind = 'selector',
          name = 'clock',
          default = 'clock_24',
          options = { 'clock_24', 'clock_12' },
          enabledBy = 'enabled',
        },
        { kind = 'header', name = 'night', description = 'night_about' },
        { key = 'quiet', kind = 'toggle', name = 'quiet', default = false, enabledBy = 'enabled' },
        {
          key = 'morning',
          kind = 'numberInput',
          name = 'morning',
          default = 6,
          min = 1,
          max = 12,
          integer = true,
          enabledBy = 'quiet',
        },
      },
    },
  },
}
```

Nothing here stores, draws or resets anything: H3UI does that from the description. A mistake in it, such as a default outside its limits, raises an error that names the group and the field.

## The words

```yaml
# l10n/HourlyChime/en.yaml
page_name: "Hourly Chime"
page_about: "Says when a new hour begins."
enabled: "Chime"
every: "Hours between chimes"
every_about: "Counted from midnight, so 3 chimes at 3:00, 6:00, 9:00 and so on."
clock: "Clock"
clock_24: "24 hours"
clock_12: "12 hours"
night: "Night"
night_about: "Chimes can stay away while you sleep."
quiet: "Quiet at night"
morning: "Until this hour"
chime: "It is {hour}:00."
```

The bottom of the page shows `every_about` while the pointer or focus is on that number, `night_about` on the two settings under the header, and `page_about` on the rest.

## Reading them

```lua
-- scripts/hourly_chime/player.lua
---@omw-context player

local core = require 'openmw.core'
local storage = require 'openmw.storage'
local time = require 'openmw_aux.time'
local ui = require 'openmw.ui'

local MathFloor = math.floor

local Settings = storage.playerSection 'SettingsHourlyChime'
local Text = core.l10n 'HourlyChime'

local HoursInDay = 24

local lastHour

---@return nil
local function onUpdate()
  local hour = MathFloor(core.getGameTime() / time.hour) % HoursInDay
  if hour == lastHour then return end

  -- The first hour seen is the one the game was loaded in, not one that has just begun.
  local began = lastHour ~= nil
  lastHour = hour
  if not began or not Settings:get 'enabled' then return end
  if hour % Settings:get 'every' ~= 0 then return end
  if Settings:get 'quiet' and hour < Settings:get 'morning' then return end

  if Settings:get 'clock' == 'clock_12' then hour = (hour + 11) % 12 + 1 end
  ui.showMessage(Text('chime', { hour = hour }))
end

return { engineHandlers = { onUpdate = onUpdate } }
```

The script reads plain player storage and does not need H3UI. It asks for each value when it needs one, so a change on the page counts from the next hour on.
