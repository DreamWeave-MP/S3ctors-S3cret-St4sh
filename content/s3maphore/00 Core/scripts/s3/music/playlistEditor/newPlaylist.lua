---@module 'doc.s3maphoreTypes'
---@omw-context player

---The page that makes a playlist: what to call it, and when and where, or against whom, it plays.

local Choices = require 'scripts.s3.music.playlistEditor.choices'
local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local StrFormat, StrMatch = string.format, string.match

local Categories = { 'Explore', 'Battle', 'Special' }
local NameFieldWidth = 220

---@param context S3maphorePlaylistEditorContext
---@param created fun() What to do once there is a playlist.
---@return S3maphorePlaylistEditorNewPage
return function(context, created)
  local session = context.session
  local name, category, place = '', 1, 1
  ---@type string?
  local failure

  local page = {}

  ---@return nil
  function page.reset()
    name, category, place, failure = '', 1, 1, nil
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
    add(Text 'Indoors', state('cellIsExterior', 'eq', false))
    return result
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function page.build(ui, size)
    ---@return string
    local function trimmed() return StrMatch(name, '^%s*(.-)%s*$') end

    ---@param lineName string
    ---@param children openmw.ui.LayoutOrElement[]
    ---@return openmw.ui.Layout
    local function line(lineName, children)
      return Widgets.line(
        ui,
        { name = lineName, width = size.x, centered = true, children = children }
      )
    end

    local field, problem = Widgets.textField(ui, {
      name = 'playlistName',
      value = name,
      width = NameFieldWidth,
      problem = failure,
      problemWidth = size.x,
      centered = true,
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

    return {
      Widgets.caption(ui, Text 'AskName', size.x),
      line('nameLine', { field }),
      problem,
      Widgets.caption(ui, Text 'AskWhen', size.x),
      line('categoryLine', {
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
        }),
      }),
      Widgets.caption(ui, Text(category == 2 and 'AskWhom' or 'AskWhere'), size.x),
      line('placeLine', {
        Widgets.selector(ui, {
          name = 'place',
          items = placeLabels,
          selected = place,
          ---@param index integer
          ---@return nil
          onSelect = function(index) place = index end,
        }),
      }),
      Widgets.caption(ui, Text 'MoreRulesLater', size.x),
      line('actions', {
        Widgets.action(ui, {
          name = 'create',
          label = Text 'CreateAndPick',
          onActivate = function()
            failure = session.create(trimmed(), Categories[category], places[place].condition)
            if failure then
              context.rebuild()
            else
              created()
            end
          end,
        }),
        Widgets.action(ui, {
          name = 'cancel',
          label = Text 'Cancel',
          onActivate = context.leavePage,
        }),
      }),
    }
  end

  return page
end
