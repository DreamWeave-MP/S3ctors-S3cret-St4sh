---@module 'doc.s3maphoreTypes'
---@omw-context player

---The page that makes a playlist: what to call it, and when and where, or against whom, it plays.

local Choices = require 'scripts.s3.music.playlistEditor.choices'
local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local StingerFields = require 'scripts.s3.music.playlistEditor.stingerFields'
local StingerTriggers = require 'scripts.s3.music.stingerTriggers'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local StrFormat, StrMatch = string.format, string.match

local Categories = { 'Explore', 'Battle', 'Special', 'Stinger' }
local LabelWidth, NameFieldWidth = 100, 220
local BoxLines = 5

---@param context S3maphorePlaylistEditorContext
---@param created fun() What to do once there is a playlist.
---@return S3maphorePlaylistEditorNewPage
return function(context, created)
  local session = context.session
  local name, description, category, place, offset = '', '', 1, 1, 0
  local trigger = StingerTriggers.known[1]
  ---@type string?
  local failure

  local page = {}

  ---@return nil
  function page.reset()
    name, description, category, place, offset, failure = '', '', 1, 1, 0, nil
    trigger = StingerTriggers.known[1]
  end

  ---What the second question can be answered with, and the condition each answer makes.
  ---@return { label: string, condition: S3maphoreConditionNode }[]
  local function answers()
    local all, rule, state =
      PlaylistConditions.all, PlaylistConditions.rule, PlaylistConditions.state
    local result = {
      { label = Text(category == 2 and 'AgainstAnyone' or 'Everywhere'), condition = all {} },
    }

    ---@param label string
    ---@param node S3maphoreConditionNode
    ---@return nil
    local function add(label, node)
      result[#result + 1] = { label = label, condition = all { node } }
    end

    if Categories[category] == 'Battle' then
      local enemies = Choices.list 'EnemyType'
      for index = 1, #enemies do
        add(
          Text('AgainstType', { type = enemies[index].label }),
          rule('combatTargetType', { enemies[index].value })
        )
      end
      add(Text 'AgainstVampires', rule 'fightingVampires')
      return result
    end

    local here = Choices.here 'place' --[[@as string?]]
    local town = here and StrMatch(here, '^(.-),')
    if here and town then
      add(Text('InPlace', { place = ConditionTree.titled(here) }), rule('cellNameExact', { here }))
    end
    if here then
      -- A town by what its name starts with, which finds the houses in it too.
      town = town or here
      add(
        Text('InTown', { place = ConditionTree.titled(town) }),
        rule('cellNameMatch', { allowed = { town }, disallowed = {} })
      )
    end

    local marker = Choices.here 'marker' --[[@as string?]]
    if marker then
      add(
        Text('NearMarker', { marker = Choices.name('MusicMarker', marker) }),
        rule('musicMarker', { marker })
      )
    end

    local region = Choices.here 'region' --[[@as string?]]
    if region then
      add(Text('InRegion', { region = Choices.name('Region', region) }), rule('region', { region }))
    end
    add(Text 'Outdoors', state('cellIsExterior', 'eq', true))
    add(Text 'Wilderness', state('cellIsWilderness', 'eq', true))
    add(Text 'Indoors', state('cellIsExterior', 'eq', false))
    return result
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function page.build(ui, size)
    local sheet = Widgets.sheet(ui, size)
    sheet.open()
    -- The fields are in the middle of the frame, with as much room to their right as the labels take.
    local middle = sheet.width() - 2 * (LabelWidth + Widgets.Gap)
    local besideName = (sheet.width() - NameFieldWidth) / 2 - Widgets.Gap

    ---@param text string
    ---@return string
    local function trim(text) return StrMatch(text, '^%s*(.-)%s*$') end

    ---@return string
    local function trimmed() return trim(name) end

    ---@param lineName string
    ---@param label string
    ---@param field openmw.ui.LayoutOrElement
    ---@param height? number
    ---@return nil
    local function line(lineName, label, field, height)
      sheet.line(lineName, {
        Widgets.clipped(ui, label, LabelWidth),
        Widgets.line(ui, {
          name = 'field',
          width = middle,
          height = height,
          centered = true,
          children = { field },
        }),
      }, false, height)
    end

    local field, problem = Widgets.textField(ui, {
      name = 'playlistName',
      value = name,
      width = NameFieldWidth,
      problem = failure,
      problemWidth = besideName,
      ---@param text string
      ---@return string?
      onChange = function(text)
        name, failure = text, nil
        return trimmed() ~= '' and session.idProblem(trimmed()) or nil
      end,
    })

    local categoryLabels, places, placeLabels = {}, answers(), {}
    for index = 1, #Categories do
      categoryLabels[index] = Text(StrFormat('PlaysDuring_%s', Categories[index]))
    end
    for index = 1, #places do
      placeLabels[index] = places[index].label
    end

    sheet.line('nameLine', { Widgets.clipped(ui, Text 'DetailTitle', besideName), field, problem })
    local boxHeight = BoxLines * Widgets.textSize(ui) + Widgets.Gap
    local box = Widgets.textField(ui, {
      name = 'playlistDescription',
      value = description,
      width = middle,
      height = boxHeight,
      multiline = true,
      problemWidth = 0,
      ---@param text string
      ---@return nil
      onChange = function(text) description = text end,
    })
    line('descriptionLine', Text 'DetailDescription', box, boxHeight)
    local categories = Widgets.selector(ui, {
      name = 'category',
      items = categoryLabels,
      selected = category,
      ---@param index integer
      ---@return nil
      onSelect = function(index)
        category, place = index, 1
        context.rebuild()
      end,
    })
    line('categoryLine', Text 'Question_When', categories)
    local isStinger = Categories[category] == 'Stinger'
    if isStinger then
      local triggers, triggersHeight = StingerFields.triggers(
        ui,
        middle,
        trigger,
        function(picked) trigger = picked end
      )
      line('triggerLine', Text 'StingerTrigger', triggers, triggersHeight)
    end
    local choices, choicesHeight = Widgets.selector(ui, {
      name = 'place',
      width = middle,
      items = placeLabels,
      selected = place,
      ---@param index integer
      ---@return nil
      onSelect = function(index) place = index end,
    })
    line('placeLine', Text(category == 2 and 'Against' or 'Question_Where'), choices, choicesHeight)

    sheet.close()

    ---@return nil
    local function create()
      local about = trim(description)
      failure = session.create(
        trimmed(),
        Categories[category],
        places[place].condition,
        about ~= '' and about or nil,
        isStinger and trigger or nil
      )
      if failure then
        context.rebuild()
      else
        created()
      end
    end

    sheet.line('actions', {
      Widgets.action(ui, { name = 'create', label = Text 'CreateAndPick', onActivate = create }),
      Widgets.action(ui, {
        name = 'paste',
        label = Text 'PasteTitle',
        onActivate = context.startPaste,
      }),
      Widgets.action(ui, {
        name = 'cancel',
        label = Text 'Cancel',
        onActivate = context.leavePage,
      }),
    }, true)

    return {
      sheet.build {
        name = 'new',
        offset = offset,
        ---@param value number
        ---@return nil
        onScroll = function(value) offset = value end,
      },
    }
  end

  return page
end
