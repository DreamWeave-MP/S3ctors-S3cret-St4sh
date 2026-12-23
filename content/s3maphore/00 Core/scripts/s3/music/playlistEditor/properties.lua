---@module 'doc.s3maphoreTypes'
---@omw-context player

---The "Options" tab: how a playlist is chosen and played.

local util = require 'openmw.util'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local MusicManager = require 'scripts.s3.music.musicManager'
local StingerFields = require 'scripts.s3.music.playlistEditor.stingerFields'
local Text = require 'scripts.s3.music.text'
local Tooltip = require 'scripts.s3.music.playlistEditor.tooltip'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'
local makePriorityScale = require 'scripts.s3.music.playlistEditor.priority'

local UtilVector2 = util.vector2

local MathHuge, MathMax, StrFormat, TableRemove, TableSort, ToNumber, ToString =
  math.huge, math.max, string.format, table.remove, table.sort, tonumber, tostring

---@type InterruptModes
local Interrupt = MusicManager.INTERRUPT
local PriorityScale = makePriorityScale(Catalog.category)

local FieldWidth, LabelWidth, StepValueWidth = 90, 186, 44
-- The search field, the button that clears it, and a row of what it finds.
local SearchHeight, ClearWidth, RowHeight = 24, 28, 20

local nameOf = MusicManager.playlistMetadata.getPlaylistDisplayName

-- What a playlist that does not say gets when it is registered.
local DefaultInterrupts =
  { Explore = Interrupt.Me, Battle = Interrupt.Other, Special = Interrupt.Never }

local StepsDown, StepsUp = { -10, -1 }, { 1, 10 }

-- By interrupt mode, which starts at 0.
local InterruptLabels = {
  Text 'InterruptMe',
  Text 'InterruptOther',
  Text 'InterruptNever',
  Text 'InterruptOverride',
}

local InterruptHelp = {
  Text 'InterruptMeHelp',
  Text 'InterruptOtherHelp',
  Text 'InterruptNeverHelp',
  Text 'InterruptOverrideHelp',
}

local Toggles = {
  { key = 'randomize', label = Text 'Shuffle' },
  { key = 'cycleTracks', label = Text 'Repeat' },
  { key = 'playOneTrack', label = Text 'PlayOnce' },
  { key = 'silent', label = Text 'StaySilent' },
}

-- Where the silence between songs comes from.
local SilenceLabels = { Text 'SilenceDefault', Text 'SilenceNone', Text 'SilenceOwn' }
local SilenceSettings, SilenceNone, SilenceOwn = 1, 2, 3
-- What a playlist file that leaves these out gets.
local LongestSilence, BorrowChance = 30, 0.5

---@param silence PlaylistSilenceParams?
---@return integer choice
local function silenceChoice(silence)
  if not silence then return SilenceSettings end
  local isNone = (silence.max or LongestSilence) == 0 and (silence.chance or 1) == 1
  return isNone and SilenceNone or SilenceOwn
end

---@param text string
---@return number? share From 0 to 1.
---@return string? problem
local function parsePercent(text)
  local percent = ToNumber(text)
  if not percent or percent < 0 or percent > 100 then return nil, Text 'ProblemPercent' end
  return percent / 100
end

---@param share number
---@return string
local function percentText(share) return StrFormat('%g', share * 100) end

---@param value number?
---@return string
local function numberText(value) return value == nil and '' or ToString(value) end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorPage
return function(context)
  local session = context.session
  local offset, picking = 0, false
  -- Whether the list of playlists to borrow from is open.
  local borrowing = false
  local listOffset, query = 0, ''
  -- That list. Its own callbacks must not hold it: that would keep every list ever built.
  ---@type H3.CollectionScroller?
  local lenderRows

  local page = {}

  ---@return nil
  function page.reset()
    offset, picking, borrowing, listOffset, query = 0, false, false, 0, ''
  end

  ---@param open boolean
  ---@return nil
  local function browse(open)
    borrowing, listOffset, query = open, 0, ''
    context.rebuild()
  end

  ---@return boolean
  function page.cancel()
    if borrowing then
      browse(false)
      return true
    end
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

  ---Borrow from a playlist, or no longer. Files may list songs to borrow too, which stay.
  ---@param id string
  ---@return nil
  local function toggleLender(id)
    local properties = session.working.properties
    local fallback = properties.fallback or {}
    local lenders = fallback.playlists or {}
    local at
    for index = 1, #lenders do
      if lenders[index] == id then at = index end
    end
    if at then
      TableRemove(lenders, at)
    else
      lenders[#lenders + 1] = id
    end

    fallback.playlists = #lenders > 0 and lenders or nil
    properties.fallback = (fallback.playlists or fallback.tracks) and fallback or nil
    context.changed()
  end

  ---@param id string
  ---@return boolean
  local function borrowsFrom(id)
    local fallback = session.working.properties.fallback
    local lenders = fallback and fallback.playlists or {}
    for index = 1, #lenders do
      if lenders[index] == id then return true end
    end
    return false
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  local function buildLenders(ui, size)
    local names, ids, items = {}, Catalog.ids(), {}
    for index = #ids, 1, -1 do
      if ids[index] == session.id or Catalog.section(ids[index]) == 'Stinger' then
        TableRemove(ids, index)
      end
    end
    for index = 1, #ids do
      names[ids[index]] = nameOf(ids[index])
    end
    TableSort(
      ids,
      ---@param left string
      ---@param right string
      ---@return boolean
      function(left, right)
        if names[left] == names[right] then return left < right end
        return names[left] < names[right]
      end
    )

    ---@param id string
    ---@return string
    local function mark(id) return borrowsFrom(id) and Text 'Added' or '' end

    for index = 1, #ids do
      local id = ids[index]
      items[index] = { name = StrFormat('lend_%s', id), label = names[id], secondary = mark(id) }
    end

    local results = ui.searchableList {
      name = 'lenders',
      gap = Widgets.Gap,
      items = items,
      query = query,
      scroll = true,
      windowed = true,
      itemHeight = RowHeight,
      offset = listOffset,
      inputProps = { size = UtilVector2(size.x - ClearWidth, SearchHeight) },
      listProps = {
        gap = Widgets.ListGap,
        size = UtilVector2(size.x, size.y - Widgets.LineHeight - SearchHeight - 2 * Widgets.Gap),
      },
      ---@param value string
      ---@return nil
      onQueryChange = function(value) query = value end,
      ---@param value number
      ---@return nil
      onScroll = function(value) listOffset = value end,
      ---@param _ H3UI.ListItemOptions
      ---@param index integer
      ---@return boolean
      onActivate = function(_, index)
        toggleLender(ids[index])
        items[index].secondary = mark(ids[index])
        if lenderRows then lenderRows.refresh() end
        return true
      end,
    }
    lenderRows = ui.scroller(results)

    return {
      Widgets.line(ui, {
        name = 'lending',
        width = size.x,
        centered = true,
        children = {
          Widgets.action(ui, {
            name = 'done',
            label = Text 'Done',
            onActivate = function() browse(false) end,
          }),
          ui.text { text = Text 'Borrow' },
        },
      }),
      results,
    }
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function page.build(ui, size)
    if borrowing then return buildLenders(ui, size) end

    local properties = session.working.properties
    local sheet = Widgets.sheet(ui, size)
    -- It is over after a song, and comes before other stingers only.
    local isStinger = properties.trigger ~= nil

    ---@param name string
    ---@param label string
    ---@param children openmw.ui.LayoutOrElement[]
    ---@param height? number
    ---@return nil
    local function add(name, label, children, height)
      ---@type openmw.ui.LayoutOrElement[]
      local content = { Widgets.clipped(ui, label, LabelWidth) }
      for index = 1, #children do
        content[index + 1] = children[index]
      end
      sheet.line(name, content, false, height)
    end

    ---@param key string
    ---@param label string
    ---@param text string
    ---@param parse fun(text: string): number?, string?
    ---@param store fun(value: number?)
    ---@return nil
    local function addNumber(key, label, text, parse, store)
      local field, problem = Widgets.textField(ui, {
        name = key,
        value = text,
        width = FieldWidth,
        problemWidth = MathMax(0, sheet.width() - LabelWidth - FieldWidth - 2 * Widgets.Gap),
        ---@param typed string
        ---@return string?
        onChange = function(typed)
          local value, reason = parse(typed)
          if not reason then store(value) end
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
      local tier = PriorityScale.split(priority)

      if not isStinger then
        add('priorityTier', Text 'Importance', {
          Widgets.action(ui, {
            name = 'open',
            label = StrFormat(picking and '%s  -' or '%s  +', tier.label),
            onActivate = function()
              picking = not picking
              context.rebuild()
            end,
          }),
        })
      end

      if picking and not isStinger then
        sheet.open(LabelWidth + Widgets.Gap, 0)
        local tiers = PriorityScale.tiers(session.lockedCategory())
        for index = 1, #tiers do
          local choice = tiers[index]
          sheet.line(StrFormat('tier_%s', choice.name), {
            ui.listItem {
              name = 'choice',
              label = choice.label,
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

      if priority == MathHuge then return end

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

      add('priorityStep', Text(isStinger and 'Importance' or 'FineTuning'), {
        step(StepsDown[1]),
        step(StepsDown[2]),
        Widgets.centeredText(ui, ToString(priority), StepValueWidth),
        step(StepsUp[1]),
        step(StepsUp[2]),
      })
    end

    ---@return nil
    local function addSilence()
      local silence = properties.silenceBetweenTracks
      local choice = silenceChoice(silence)
      sheet.open()
      add('silence', Text 'Silence', {
        (
          Widgets.selector(ui, {
            name = 'silence',
            items = SilenceLabels,
            selected = choice,
            ---@param index integer
            ---@return nil
            onSelect = function(index)
              properties.silenceBetweenTracks = index == SilenceNone and { min = 0, max = 0 }
                or index == SilenceOwn and { min = 0, max = LongestSilence }
                or nil
              context.changed()
              context.rebuild()
            end,
          })
        ),
      })

      if silence and choice == SilenceOwn then
        ---Whole seconds that keep the shortest below the longest.
        ---@param field 'min'|'max'
        ---@return fun(text: string): number?, string?
        local function parser(field)
          return function(text)
            local value, problem = session.parseSeconds(text)
            if problem then return nil, problem end
            if not value or value % 1 ~= 0 then return nil, Text 'ProblemSeconds' end
            local least = field == 'min' and value or silence.min or 0
            local most = field == 'max' and value or silence.max or LongestSilence
            if most < least then return nil, Text 'ProblemRange' end
            return value
          end
        end

        addNumber(
          'silenceMin',
          Text 'SilenceMin',
          numberText(silence.min or 0),
          parser 'min',
          function(value) silence.min = value end
        )
        addNumber(
          'silenceMax',
          Text 'SilenceMax',
          numberText(silence.max or LongestSilence),
          parser 'max',
          function(value) silence.max = value end
        )
        addNumber(
          'silenceChance',
          Text 'SilenceChance',
          percentText(silence.chance or 1),
          parsePercent,
          function(value) silence.chance = value end
        )
      end
      sheet.close()
    end

    ---@return nil
    local function addBorrowing()
      local fallback = properties.fallback
      local lenders = fallback and fallback.playlists or {}
      sheet.open()
      add('borrow', Text 'Borrow', {
        Widgets.action(ui, {
          name = 'pick',
          label = Text 'BorrowPick',
          onActivate = function() browse(true) end,
        }),
      })

      for index = 1, #lenders do
        local id = lenders[index]
        add(StrFormat('lender%d', index), '', {
          Widgets.action(ui, {
            name = 'remove',
            label = Text 'Remove',
            onActivate = function()
              toggleLender(id)
              context.rebuild()
            end,
          }),
          ui.text { text = nameOf(id) },
        })
      end
      if #lenders > 0 then
        addNumber(
          'borrowChance',
          Text 'BorrowChance',
          percentText(fallback.playlistChance or BorrowChance),
          parsePercent,
          function(value) fallback.playlistChance = value end
        )
      end
      sheet.close()
    end

    ---@return nil
    local function addInterruption()
      local interrupt = 1
        + (properties.interruptMode or DefaultInterrupts[Catalog.category(properties.priority)])
      local modes, modesHeight = Widgets.selector(ui, {
        name = 'interruptMode',
        width = sheet.width() - LabelWidth - Widgets.Gap,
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
      })
      add('interruptMode', Text 'Interruption', { modes }, modesHeight)
    end

    sheet.open()
    add('id', Text 'PlaylistId', { ui.text { text = session.id } })
    addPriority()
    sheet.close()

    sheet.open()
    if isStinger then
      local width = sheet.width() - LabelWidth - Widgets.Gap
      StingerFields.add(ui, context, width, add, addNumber)
    else
      addInterruption()
    end

    if not isStinger or properties.stinger.mode == 'replace' then
      addNumber(
        'fadeOut',
        Text 'FadeOut',
        numberText(properties.fadeOut),
        session.parseSeconds,
        function(value) properties.fadeOut = value end
      )
    end

    -- Of these, only the first means anything to a stinger.
    for index = 1, isStinger and 1 or #Toggles do
      local toggle = Toggles[index]
      add(toggle.key, toggle.label, {
        ui.toggle {
          name = toggle.key,
          value = properties[toggle.key] == true,
          onLabel = Text 'AnswerYes',
          offLabel = Text 'AnswerNo',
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
    if not isStinger then
      addSilence()
      addBorrowing()
    end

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
