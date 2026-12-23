---@module 'doc.s3maphoreTypes'
---@omw-context player

---The page that makes a playlist: what to call it, and when and where, or against whom, it plays.

local Choices = require 'scripts.s3.music.playlistEditor.choices'
local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local MathMax, MathMin, StrFormat, StrMatch, TableInsert =
  math.max, math.min, string.format, string.match, table.insert

local Categories = { 'Explore', 'Battle', 'Special' }
local LabelWidth, NameFieldWidth, DescriptionFieldWidth = 120, 220, 460
local BoxLines = 5

---@param context S3maphorePlaylistEditorContext
---@param created fun() What to do once there is a playlist.
---@return S3maphorePlaylistEditorNewPage
return function(context, created)
  local session = context.session
  local name, description, category, place, offset = '', '', 1, 1, 0
  ---@type string?
  local failure

  local page = {}

  ---@return nil
  function page.reset()
    name, description, category, place, offset, failure = '', '', 1, 1, 0, nil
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

    ---@param text string
    ---@return string
    local function trim(text) return StrMatch(text, '^%s*(.-)%s*$') end

    ---@return string
    local function trimmed() return trim(name) end

    ---@param lineName string
    ---@param label string
    ---@param children openmw.ui.LayoutOrElement[]
    ---@param height? number
    ---@return nil
    local function line(lineName, label, children, height)
      TableInsert(children, 1, Widgets.clipped(ui, label, LabelWidth))
      sheet.line(lineName, children, false, height)
    end

    local field, problem = Widgets.textField(ui, {
      name = 'playlistName',
      value = name,
      width = NameFieldWidth,
      problem = failure,
      problemWidth = MathMax(0, sheet.width() - LabelWidth - NameFieldWidth - 4 * Widgets.Gap),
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

    sheet.open()
    line('nameLine', Text 'DetailTitle', { field, problem })
    local boxHeight = BoxLines * Widgets.textSize(ui) + Widgets.Gap
    line('descriptionLine', Text 'DetailDescription', {
      (
        Widgets.textField(ui, {
          name = 'playlistDescription',
          value = description,
          width = MathMin(DescriptionFieldWidth, sheet.width() - LabelWidth - Widgets.Gap),
          height = boxHeight,
          multiline = true,
          problemWidth = 0,
          ---@param text string
          ---@return nil
          onChange = function(text) description = text end,
        })
      ),
    }, boxHeight)
    line('categoryLine', Text 'Question_When', {
      (
        Widgets.selector(ui, {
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
      ),
    })
    local choices, choicesHeight = Widgets.selector(ui, {
      name = 'place',
      width = sheet.width() - LabelWidth - Widgets.Gap,
      items = placeLabels,
      selected = place,
      ---@param index integer
      ---@return nil
      onSelect = function(index) place = index end,
    })
    line(
      'placeLine',
      Text(category == 2 and 'Against' or 'Question_Where'),
      { choices },
      choicesHeight
    )

    sheet.close()

    ---@return nil
    local function create()
      local about = trim(description)
      failure = session.create(
        trimmed(),
        Categories[category],
        places[place].condition,
        about ~= '' and about or nil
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
