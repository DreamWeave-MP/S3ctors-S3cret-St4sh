---@module 'doc.s3maphoreTypes'
---@omw-context player

---What sets off a stinger and how it plays, for the "Options" tab and wherever a trigger is named.

local StingerTriggers = require 'scripts.s3.music.stingerTriggers'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local StrFormat, ToString = string.format, tostring

local ModeLabels = { Text 'StingerOverlay', Text 'StingerReplace' }

local StingerFields = {}

---What to call a trigger. One that is up to another mod is called what it is.
---@param trigger string
---@return string
function StingerFields.name(trigger)
  if not StingerTriggers.isKnown(trigger) then return trigger end
  return Text(StrFormat('Trigger_%s', trigger))
end

---The triggers to pick from, and one that is none of S3maphore's.
---@param ui H3UI.Scope
---@param width number
---@param current string
---@param onPick fun(trigger: string)
---@return openmw.ui.Layout selector
---@return number height
function StingerFields.triggers(ui, width, current, onPick)
  local triggers, labels, selected = {}, {}, 1
  for index = 1, #StingerTriggers.known do
    triggers[index] = StingerTriggers.known[index]
  end
  if not StingerTriggers.isKnown(current) then triggers[#triggers + 1] = current end
  for index = 1, #triggers do
    labels[index] = StingerFields.name(triggers[index])
    if triggers[index] == current then selected = index end
  end

  return Widgets.selector(ui, {
    name = 'trigger',
    width = width,
    items = labels,
    selected = selected,
    ---@param index integer
    ---@return nil
    onSelect = function(index) onPick(triggers[index]) end,
  })
end

---@param ui H3UI.Scope
---@param context S3maphorePlaylistEditorContext
---@param width number
---@param add fun(name: string, label: string, children: openmw.ui.LayoutOrElement[], height?: number)
---@param addNumber fun(key: string, label: string, text: string, parse: (fun(text: string): number?, string?), store: fun(value: number?))
---@return nil
function StingerFields.add(ui, context, width, add, addNumber)
  local session = context.session
  local properties = session.working.properties
  local options = properties.stinger

  local triggers, height = StingerFields.triggers(ui, width, properties.trigger, function(trigger)
    properties.trigger = trigger
    context.changed()
  end)
  add('trigger', Text 'StingerTrigger', { triggers }, height)

  add('stingerMode', Text 'StingerMode', {
    (
      Widgets.selector(ui, {
        name = 'stingerMode',
        items = ModeLabels,
        selected = options.mode == 'replace' and 2 or 1,
        ---@param index integer
        ---@return nil
        onSelect = function(index)
          options.mode = StingerTriggers.modes[index]
          context.changed()
          context.rebuild()
        end,
      })
    ),
  })

  addNumber(
    'stingerCooldown',
    Text 'StingerCooldown',
    ToString(options.cooldown or StingerTriggers.DefaultCooldown),
    session.parseSeconds,
    function(value) options.cooldown = value end
  )
end

return StingerFields
