---@module 'doc.s3maphoreTypes'
---@omw-context player

---The Properties tab: how a playlist is chosen and played.

local Catalog = require 'scripts.s3.music.playlistCatalog'
local MusicManager = require 'scripts.s3.music.musicManager'
local Tooltip = require 'scripts.s3.music.playlistEditor.tooltip'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'
local makePriorityScale = require 'scripts.s3.music.playlistEditor.priority'

local MathHuge, MathMax, StrFormat, ToString = math.huge, math.max, string.format, tostring

---@type InterruptModes
local Interrupt = MusicManager.INTERRUPT
local PriorityScale = makePriorityScale(Catalog.category)

local FieldWidth, LabelWidth, StepValueWidth = 90, 216, 44

-- What a playlist that does not say gets when it is registered.
local DefaultInterrupts =
  { Explore = Interrupt.Me, Battle = Interrupt.Other, Special = Interrupt.Never }

local StepsDown, StepsUp = { -10, -1 }, { 1, 10 }

-- By interrupt mode, which starts at 0.
local InterruptLabels = {
  'Me: as exploration music',
  'Other: as battle music',
  'Never: finishes its track first',
  'Override: always cuts in',
}

local InterruptHelp = {
  'Stops for any other playlist. With "Finish Previous Track" on, it finishes its track before another one set to Me.',
  'Stops for any other playlist. With "Finish Previous Track" on, it finishes its track before another one set to Other.',
  'Always finishes its track. Only a playlist set to Override can cut it short.',
  'Starts at once, even over a playlist set to Never. Any other playlist can cut it short in turn.',
}

local Toggles = {
  { key = 'randomize', label = 'Shuffle tracks' },
  { key = 'cycleTracks', label = 'Repeat when all have played' },
  { key = 'playOneTrack', label = 'Play one track each time' },
  { key = 'deactivateAfterEnd', label = 'Switch off after a track' },
}

---@param value number?
---@return string
local function numberText(value) return value == nil and '' or ToString(value) end

---@param tier S3maphorePriorityTier
---@return string
local function tierText(tier)
  if tier.value == MathHuge then return tier.label end
  return StrFormat('%s (%s)', tier.label, ToString(tier.value))
end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorPage
return function(context)
  local session = context.session
  local offset, picking = 0, false

  local page = {}

  ---@return nil
  function page.reset()
    offset, picking = 0, false
  end

  ---@return boolean
  function page.cancel()
    if not picking then return false end
    picking = false
    context.rebuild()
    return true
  end

  ---@param priority number
  ---@return nil
  local function setPriority(priority)
    local properties = session.working.properties
    properties.priority = priority
    -- A playlist that never plays by itself has no category to take this from.
    if priority == MathHuge and not properties.interruptMode then
      properties.interruptMode = Interrupt.Me
    end
    context.changed()
    context.rebuild()
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function page.build(ui, size)
    local properties = session.working.properties
    local sheet = Widgets.sheet(ui, size)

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
      sheet.line(name, content)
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
        problemWidth = MathMax(0, sheet.width() - LabelWidth - FieldWidth - 2 * Widgets.Gap),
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

    ---The tier a playlist is in, opening into the others, and the steps away from it.
    ---@return nil
    local function addPriority()
      local priority = properties.priority
      local tier, away = PriorityScale.split(priority)

      add('priorityTier', 'Priority', {
        Widgets.action(ui, {
          name = 'open',
          label = StrFormat(picking and '%s  -' or '%s  +', tierText(tier)),
          onActivate = function()
            picking = not picking
            context.rebuild()
          end,
        }),
      })

      if picking then
        sheet.open(LabelWidth + Widgets.Gap, 0)
        local tiers = PriorityScale.tiers(session.lockedCategory())
        for index = 1, #tiers do
          local choice = tiers[index]
          sheet.line(StrFormat('tier_%s', choice.name), {
            ui.listItem {
              name = 'choice',
              label = tierText(choice),
              selected = choice == tier,
              ---@return boolean
              onActivate = function()
                picking = false
                setPriority(choice.value)
                return true
              end,
            },
          })
        end
        sheet.close()
      end

      if priority == MathHuge then
        add('priorityStep', 'Fine-tuning', { ui.text { text = 'Does not apply', tone = 'muted' } })
        return
      end

      ---@param by number
      ---@return openmw.ui.Layout
      local function step(by)
        local moved = PriorityScale.shift(priority, by)
        return Widgets.action(ui, {
          name = StrFormat('step%d', by),
          label = StrFormat('%+d', by),
          enabled = moved ~= nil,
          onActivate = function() setPriority(moved or priority) end,
        })
      end

      add('priorityStep', 'Fine-tuning', {
        step(StepsDown[1]),
        step(StepsDown[2]),
        Widgets.centeredText(ui, away == 0 and '0' or StrFormat('%+g', away), StepValueWidth),
        step(StepsUp[1]),
        step(StepsUp[2]),
      })
      add('priorityResult', '', {
        ui.text {
          text = StrFormat('Plays at %s. The lowest number wins.', ToString(priority)),
          tone = 'muted',
        },
      })
    end

    sheet.open()
    add('id', 'ID', { ui.text { text = session.id } })
    addPriority()
    sheet.close()

    sheet.open()
    local interrupt = 1
      + (properties.interruptMode or DefaultInterrupts[Catalog.category(properties.priority)])
    add('interruptMode', 'Interruption', {
      Widgets.selector(ui, {
        name = 'interruptMode',
        items = InterruptLabels,
        selected = interrupt,
        events = Tooltip.events(function() return InterruptHelp[interrupt] end),
        ---@param index integer
        ---@return nil
        onSelect = function(index)
          interrupt = index
          properties.interruptMode = index - 1
          context.changed()
        end,
      }),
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

    sheet.close()

    return {
      sheet.build {
        name = 'properties',
        offset = offset,
        ---@param value number
        ---@return nil
        onScroll = function(value) offset = value end,
      },
    }
  end

  return page
end
