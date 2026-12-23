---@module 'doc.s3maphoreTypes'
---@omw-context player

---The Properties tab: how a playlist is chosen and played.

local util = require 'openmw.util'

local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local MathHuge, StrFormat, ToString = math.huge, string.format, tostring

local UtilVector2 = util.vector2

local FieldWidth, LabelWidth = 90, 216

-- By interrupt mode, which starts at 0.
local InterruptLabels = {
  'Me: as exploration music',
  'Other: as battle music',
  'Never: finishes its track first',
  'Override: always cuts in',
}

local Toggles = {
  { key = 'randomize', label = 'Shuffle tracks' },
  { key = 'cycleTracks', label = 'Repeat when all have played' },
  { key = 'playOneTrack', label = 'Play one track each time' },
  { key = 'deactivateAfterEnd', label = 'Switch off after a track' },
}

---@param value number?
---@return string
local function numberText(value)
  if value == nil then return '' end
  return value == MathHuge and 'Never' or ToString(value)
end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorPage
return function(context)
  local session = context.session
  local offset = 0

  local page = {}

  ---@return nil
  function page.reset() offset = 0 end

  ---@return boolean
  function page.cancel() return false end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function page.build(ui, size)
    local properties = session.working.properties
    local width = size.x - Widgets.ScrollBarSpace
    local lines = {}

    ---@param name string
    ---@param label string
    ---@param children openmw.ui.LayoutOrElement[]
    ---@return nil
    local function add(name, label, children)
      ---@type openmw.ui.LayoutOrElement[]
      local content = { Widgets.clipped(ui, label, LabelWidth) }
      for index = 1, #children do
        content[index + 1] = children[index]
      end
      lines[#lines + 1] = Widgets.line(ui, { name = name, width = width, children = content })
    end

    ---@param key string
    ---@param label string
    ---@param parse fun(text: string): number?, string?
    ---@return nil
    local function addNumber(key, label, parse)
      local field, problem = Widgets.textField(ui, {
        name = key,
        value = numberText(properties[key]),
        width = FieldWidth,
        problemWidth = width - LabelWidth - FieldWidth - 2 * Widgets.Gap,
        ---@param text string
        ---@return string?
        onChange = function(text)
          local value, reason = parse(text)
          if value then properties[key] = value end
          session.setInvalid(key, reason)
          context.changed()
          return reason
        end,
      })
      add(key, label, { field, problem })
    end

    add('id', 'ID', { ui.text { text = session.id } })

    local locked = session.lockedCategory()
    addNumber(
      'priority',
      locked and StrFormat('Priority (%s)', locked) or 'Priority (lowest wins)',
      session.parsePriority
    )

    add('interruptMode', 'Interruption', {
      ui.selector {
        name = 'interruptMode',
        items = InterruptLabels,
        selected = (properties.interruptMode or 0) + 1,
        ---@param index integer
        ---@return nil
        onSelect = function(index)
          properties.interruptMode = index - 1
          context.changed()
        end,
      },
    })

    addNumber('fadeOut', 'Fade out (seconds)', session.parseFadeOut)

    for index = 1, #Toggles do
      local toggle = Toggles[index]
      add(toggle.key, toggle.label, {
        ui.toggle {
          name = toggle.key,
          value = properties[toggle.key] == true,
          onLabel = 'Yes',
          offLabel = 'No',
          ---@param value boolean
          ---@return nil
          onChange = function(value)
            properties[toggle.key] = value
            context.changed()
          end,
        },
      })
    end

    return {
      ui.list {
        name = 'properties',
        items = lines,
        scroll = true,
        itemHeight = Widgets.LineHeight,
        offset = offset,
        ---@param value number
        ---@return nil
        onScroll = function(value) offset = value end,
        props = { size = UtilVector2(size.x, size.y) },
      },
    }
  end

  return page
end
