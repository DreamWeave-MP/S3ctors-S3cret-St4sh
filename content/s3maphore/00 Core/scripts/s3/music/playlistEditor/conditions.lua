---@module 'doc.s3maphoreTypes'
---@omw-context player

---The "When it plays" tab: one card a rule, and a card around each group. The one picked opens into
---its fields and what can be done with it.

local util = require 'openmw.util'

local Choices = require 'scripts.s3.music.playlistEditor.choices'
local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local MathMax, MathMin, Next, StrFormat, StrMatch, TableRemove, ToString, Type =
  math.max, math.min, next, string.format, string.match, table.remove, tostring, type

local UtilVector2 = util.vector2

local Registry = PlaylistConditions.registry

local TextFieldWidth = 200
local LargestListField, RemoveWidth, SmallestListField = 260, 90, 120
local LabelWidth = 130
-- What a list item keeps around its text.
local SummaryPadding = 2
local ClearWidth, RowHeight, SearchHeight = 28, 20, 24

---@param items any[]
---@return boolean
local function isBlank(items)
  for index = 1, #items do
    local item = items[index]
    local name = Type(item) == 'table' and (item.name or '-') or item
    if StrMatch(name, '%S') then return false end
  end
  return true
end

---@param items any[]
---@return any[]
local function cloned(items)
  local result = {}
  for index = 1, #items do
    local item = items[index]
    if Type(item) == 'table' then
      local copy = {}
      for key, value in Next, item do
        copy[key] = value
      end
      item = copy
    end
    result[index] = item
  end
  return result
end

---Where a value is in what was typed, whether that is names or rows that start with one.
---@param items any[]
---@param value string
---@return integer?
local function positionOf(items, value)
  for index = 1, #items do
    local item = items[index]
    if (Type(item) == 'table' and item.name or item) == value then return index end
  end
end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorPage
return function(context)
  local session = context.session

  ---@type string?
  local openKey
  -- What is typed into the lists of the open rule, blank lines and all.
  ---@type table<string, any[]>
  local drafts = {}
  ---@type { path: integer[], replace: boolean }?
  local picking
  -- The field of the open rule whose values are being picked from a list.
  ---@type { path: integer[], key: string }?
  local choosing
  -- The values on screen. Its own callbacks must not hold it: that would keep every list ever built.
  ---@type H3.CollectionScroller?
  local choiceRows
  local offset, pickerOffset, query = 0, 0, ''

  local page = {}

  ---@param key? string
  ---@return nil
  local function open(key)
    openKey, drafts, choosing = key, {}, nil
  end

  ---@return nil
  function page.reset()
    open(nil)
    picking, offset, pickerOffset, query = nil, 0, 0, ''
  end

  ---@return boolean
  function page.cancel()
    if picking then
      picking = nil
    elseif choosing then
      choosing = nil
    elseif openKey then
      open(nil)
    else
      return false
    end
    context.rebuild()
    return true
  end

  ---The tree as it is now. Typing changes it without drawing the page again, so a handler asks for
  ---it when it runs.
  ---@return S3maphoreConditionNode
  local function tree() return session.condition() end

  ---Put an edited tree in the working copy and draw it.
  ---@param root S3maphoreConditionNode
  ---@param key? string The rule to leave open.
  ---@return nil
  local function apply(root, key)
    session.setCondition(root)
    open(key)
    context.changed()
    context.rebuild()
  end

  ---Store what a field of a rule says now.
  ---@param path integer[]
  ---@param field S3maphoreConditionField
  ---@param value any
  ---@return string? problem
  local function store(path, field, value)
    local updated, problem = ConditionTree.update(
      tree(),
      path,
      ---@param node S3maphoreConditionNode
      ---@return nil
      function(node) field.store(node, value) end
    )
    if updated then session.setCondition(updated) end
    context.changed()
    return problem
  end

  ---What is typed into a list, which can hold more than what is stored.
  ---@param field S3maphoreConditionField
  ---@return any[]
  local function draftOf(field)
    local items = drafts[field.key]
    if not items then
      items = cloned(field.value)
      drafts[field.key] = items
    end
    return items
  end

  ---@param path integer[]
  ---@param replace boolean
  ---@return nil
  local function pick(path, replace)
    picking, pickerOffset, query = { path = path, replace = replace }, 0, ''
    context.rebuild()
  end

  ---A page with a button to leave it, what to do, and a list to search.
  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@param button string
  ---@param prompt string
  ---@param items H3UI.ListItemOptions[]
  ---@param onActivate fun(index: integer): boolean
  ---@return openmw.ui.LayoutOrElement[]
  local function buildChooser(ui, size, button, prompt, items, onActivate)
    local results = ui.searchableList {
      name = 'choices',
      gap = Widgets.Gap,
      items = items,
      query = query,
      scroll = true,
      windowed = true,
      itemHeight = RowHeight,
      offset = pickerOffset,
      inputProps = { size = UtilVector2(size.x - ClearWidth, SearchHeight) },
      listProps = {
        gap = Widgets.ListGap,
        size = UtilVector2(size.x, size.y - Widgets.LineHeight - SearchHeight - 2 * Widgets.Gap),
      },
      ---@param item H3UI.ListItemOptions
      ---@return string
      text = function(item)
        return item.name and StrFormat('%s %s', item.label, item.secondary or '') or ''
      end,
      ---@param value string
      ---@return nil
      onQueryChange = function(value) query = value end,
      ---@param value number
      ---@return nil
      onScroll = function(value) pickerOffset = value end,
      ---@param _ H3UI.ListItemOptions
      ---@param index integer
      ---@return boolean
      onActivate = function(_, index) return onActivate(index) end,
    }
    choiceRows = ui.scroller(results)

    return {
      Widgets.line(ui, {
        name = 'chooser',
        width = size.x,
        centered = true,
        children = {
          Widgets.action(ui, {
            name = 'done',
            label = button,
            onActivate = function() page.cancel() end,
          }),
          ui.text { text = prompt },
        },
      }),
      results,
    }
  end

  ---The kinds of rule, under the question each answers.
  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@param target { path: integer[], replace: boolean }
  ---@return openmw.ui.LayoutOrElement[]
  local function buildPicker(ui, size, target)
    ---@type H3UI.ListItemOptions[]
    local items = {}
    ---@type table<integer, S3maphoreConditionSpec>
    local specs = {}
    local question
    for index = 1, #Registry.ordered do
      local spec = Registry.ordered[index]
      if spec.question ~= question then
        question = spec.question
        -- A heading has no name, which keeps it out of what a search finds.
        items[#items + 1] = { label = Text(StrFormat('Question_%s', question)), selected = true }
      end
      items[#items + 1] = { name = spec.id, label = ConditionTree.label(spec) }
      specs[#items] = spec
    end

    return buildChooser(
      ui,
      size,
      Text 'Cancel',
      Text(target.replace and 'PromptReplaceRule' or 'PromptAddRule'),
      items,
      ---@param index integer
      ---@return boolean
      function(index)
        if not specs[index] then return false end

        local node = ConditionTree.newNode(specs[index])
        local root = tree()
        picking = nil
        if target.replace then
          apply(ConditionTree.replace(root, target.path, node), ConditionTree.key(target.path))
        else
          local added, path = ConditionTree.add(root, target.path, node)
          apply(added, ConditionTree.key(path))
        end
        return true
      end
    )
  end

  ---Everything a field can hold, to add and take out.
  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@param path integer[]
  ---@param field S3maphoreConditionField
  ---@return openmw.ui.LayoutOrElement[]
  local function buildChoices(ui, size, path, field)
    local choices, values, items = Choices.list(field.options), draftOf(field), {}

    ---@param choice S3maphoreChoice
    ---@return string
    local function status(choice)
      if positionOf(values, choice.value) then return Text 'Added' end
      return choice.detail or ''
    end

    for index = 1, #choices do
      local choice = choices[index]
      items[index] = { name = choice.value, label = choice.label, secondary = status(choice) }
    end

    return buildChooser(
      ui,
      size,
      Text 'Done',
      Text 'PromptChoose',
      items,
      ---@param index integer
      ---@return boolean
      function(index)
        local value = choices[index].value
        local at = positionOf(values, value)
        if at then
          TableRemove(values, at)
        elseif field.kind == 'rows' then
          local row = field.blank()
          row.name = value
          values[#values + 1] = row
        else
          values[#values + 1] = value
        end
        store(path, field, values)
        items[index].secondary = status(choices[index])
        if choiceRows then choiceRows.refresh() end
        return true
      end
    )
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@param root S3maphoreConditionNode
  ---@return openmw.ui.LayoutOrElement[]
  local function buildTree(ui, size, root)
    local sheet = Widgets.sheet(ui, size)

    ---@param row S3maphoreConditionRow
    ---@param key string
    ---@param redrawSummary fun()
    ---@return nil
    local function addFields(row, key, redrawSummary)
      ---@param field S3maphoreConditionField
      ---@param value any
      ---@return string?
      local function keep(field, value)
        local problem = store(row.innerPath, field, value)
        redrawSummary()
        return problem
      end

      ---What can be put in a list, and a hint while it is empty.
      ---@param field S3maphoreConditionField
      ---@param items any[]
      ---@return fun() refreshHint
      local function addListHeading(field, items)
        ---@param scope H3UI.Scope
        ---@return openmw.ui.Layout
        local function hint(scope)
          return scope.text {
            name = 'hint',
            text = isBlank(items) and field.emptyHint or '',
            tone = 'negative',
          }
        end

        -- On its own, so it comes and goes while a value is typed.
        local hintHolder
        local hintElement, hintUi = ui.isolate(
          ---@param scope H3UI.Scope
          ---@return openmw.ui.Layout
          function(scope)
            hintHolder = scope.row { name = 'holder', children = { hint(scope) } }
            return hintHolder
          end
        )

        ---@type openmw.ui.LayoutOrElement[]
        local children = { Widgets.clipped(ui, field.label, LabelWidth) }
        if field.options then
          children[#children + 1] = Widgets.action(ui, {
            name = 'choose',
            label = Text 'Choose',
            onActivate = function()
              choosing = { key = field.key, path = row.innerPath }
              pickerOffset, query = 0, ''
              context.rebuild()
            end,
          })
        end
        if not field.closed then
          children[#children + 1] = Widgets.action(ui, {
            name = 'addValue',
            label = Text(field.options and 'TypeValue' or 'AddValue'),
            onActivate = function()
              items[#items + 1] = field.kind == 'rows' and field.blank() or ''
              if field.kind == 'rows' then store(row.innerPath, field, items) end
              context.rebuild()
            end,
          })
        end
        if field.here then
          local here = Choices.here(field.here) --[[@as any]]
          children[#children + 1] = Widgets.action(ui, {
            name = 'here',
            label = Text 'UseHere',
            enabled = here ~= nil,
            onActivate = function()
              if Type(here) == 'table' or not positionOf(items, here) then
                items[#items + 1] = here
              end
              store(row.innerPath, field, items)
              context.rebuild()
            end,
          })
        end
        children[#children + 1] = hintElement
        sheet.line(StrFormat('%s_%s', key, field.key), children)

        return function() hintUi.setChildren(hintHolder, { hint(hintUi) }) end
      end

      ---@param field S3maphoreConditionField
      ---@param items any[]
      ---@param index integer
      ---@return openmw.ui.Layout
      local function removeAction(field, items, index)
        return Widgets.action(ui, {
          name = 'remove',
          label = Text 'Remove',
          onActivate = function()
            TableRemove(items, index)
            store(row.innerPath, field, items)
            context.rebuild()
          end,
        })
      end

      ---@param field S3maphoreConditionField
      ---@return nil
      local function addList(field)
        local items = draftOf(field)
        local refreshHint = addListHeading(field, items)
        local width = MathMax(
          SmallestListField,
          MathMin(LargestListField, sheet.width() - LabelWidth - RemoveWidth - 2 * Widgets.Gap)
        )

        for index = 1, #items do
          local name = Choices.name(field.options, items[index])
          local value, problem
          if field.closed or name ~= items[index] then
            value = Widgets.clipped(ui, name, width)
          else
            value, problem = Widgets.textField(ui, {
              name = 'value',
              value = items[index],
              width = width,
              problemWidth = 0,
              ---@param text string
              ---@return string?
              onChange = function(text)
                items[index] = text
                refreshHint()
                return keep(field, items)
              end,
            })
          end
          sheet.line(StrFormat('%s_%s_%d', key, field.key, index), {
            ui.spacer { width = LabelWidth, height = 1 },
            value,
            removeAction(field, items, index),
            problem,
          })
        end
      end

      ---@param field S3maphoreConditionField
      ---@return nil
      local function addRows(field)
        local items = draftOf(field)
        local refreshHint = addListHeading(field, items)

        for index = 1, #items do
          local item, children, problems = items[index], {}, {}
          for position = 1, #field.columns do
            local column = field.columns[position]
            local value = item[column.key]
            local name = column.options and Choices.name(column.options, value)
            if column.label ~= '' then children[#children + 1] = ui.text { text = column.label } end
            if name and name ~= value then
              children[#children + 1] = Widgets.clipped(ui, name, column.width)
            else
              local fieldName = StrFormat('%s_%s_%d_%s', key, field.key, index, column.key)
              children[#children + 1], problems[#problems + 1] = Widgets.textField(ui, {
                name = column.key,
                value = value == nil and '' or ToString(value),
                width = column.width,
                problemWidth = 0,
                ---@param text string
                ---@return string?
                onChange = function(text)
                  local parsed, reason = column.parse(text)
                  if not reason then
                    item[column.key] = parsed
                    reason = keep(field, items)
                  end
                  refreshHint()
                  session.setInvalid(fieldName, reason)
                  context.changed()
                  return reason
                end,
              })
            end
          end
          children[#children + 1] = removeAction(field, items, index)
          for position = 1, #problems do
            children[#children + 1] = problems[position]
          end
          sheet.line(StrFormat('%s_%s_%d', key, field.key, index), children)
        end
      end

      ---@param field S3maphoreConditionField
      ---@return nil
      local function addChoice(field)
        local labels, selected = {}, 1
        for choice = 1, #field.choices do
          local value = field.choices[choice]
          labels[choice] = field.labels and field.labels[value] or value
          if value == field.value then selected = choice end
        end
        sheet.line(StrFormat('%s_%s', key, field.key), {
          Widgets.clipped(ui, field.label, LabelWidth),
          Widgets.selector(ui, {
            name = 'value',
            items = labels,
            selected = selected,
            ---@param choice integer
            ---@return nil
            onSelect = function(choice)
              keep(field, field.choices[choice])
              if field.rebuilds then
                drafts = {}
                context.rebuild()
              end
            end,
          }),
        })
      end

      ---@param field S3maphoreConditionField
      ---@return nil
      local function addText(field)
        local name = StrFormat('%s_%s', key, field.key)
        local width = field.width or TextFieldWidth
        local input, problem = Widgets.textField(ui, {
          name = 'value',
          value = field.value == nil and '' or ToString(field.value),
          width = width,
          problemWidth = MathMax(0, sheet.width() - LabelWidth - width - 2 * Widgets.Gap),
          ---@param text string
          ---@return string?
          onChange = function(text)
            local value, reason = field.parse(text)
            if not reason then reason = keep(field, value) end
            session.setInvalid(name, reason)
            context.changed()
            return reason
          end,
        })
        sheet.line(name, { Widgets.clipped(ui, field.label, LabelWidth), input, problem })
      end

      local builders = { choice = addChoice, list = addList, rows = addRows, text = addText }
      local fields = ConditionTree.fields(row.node)
      for index = 1, #fields do
        builders[fields[index].kind](fields[index])
      end
    end

    ---@param row S3maphoreConditionRow
    ---@param key string
    ---@return nil
    local function addActions(row, key)
      local actions = {}
      if ConditionTree.isGroup(row.node) then
        local toAny = row.node.kind == 'and'
        actions[#actions + 1] = Widgets.action(ui, {
          name = 'kind',
          label = Text(toAny and 'NeedAny' or 'NeedAll'),
          onActivate = function()
            apply(
              ConditionTree.setGroupKind(tree(), row.innerPath, toAny and 'or' or 'and'),
              ConditionTree.key(row.path)
            )
          end,
        })
      else
        actions[#actions + 1] = Widgets.action(ui, {
          name = 'replace',
          label = Text 'Replace',
          onActivate = function() pick(row.innerPath, true) end,
        })
      end
      if row.negated or not ConditionTree.isYesOrNo(row.node) then
        actions[#actions + 1] = Widgets.action(ui, {
          name = 'negate',
          label = Text(row.negated and 'MakeSo' or 'MakeNot'),
          onActivate = function()
            apply(ConditionTree.negate(tree(), row.path), ConditionTree.key(row.path))
          end,
        })
      end
      actions[#actions + 1] = Widgets.action(ui, {
        name = 'remove',
        label = Text(#row.path == 0 and 'RemoveAll' or 'Remove'),
        tone = 'negative',
        onActivate = function() apply(ConditionTree.remove(tree(), row.path)) end,
      })
      sheet.line(StrFormat('%s_actions', key), actions)
    end

    ---@param row S3maphoreConditionRow
    ---@return nil
    local function addCondition(row)
      local key = StrFormat('c%s', ConditionTree.key(row.path))
      local isOpen = openKey == ConditionTree.key(row.path)

      local summaryWidth, textSize = sheet.width() - 2 * SummaryPadding, Widgets.textSize(ui)
      local textHeight = Widgets.lineCount(row.summary, summaryWidth, textSize) * textSize
      local height = textHeight + 2 * SummaryPadding

      ---@param scope H3UI.Scope
      ---@param summary string
      ---@return openmw.ui.Layout
      local function summaryItem(scope, summary)
        return scope.listItem {
          name = 'summary',
          label = summary,
          labelProps = {
            autoSize = false,
            multiline = true,
            size = UtilVector2(summaryWidth, textHeight),
            wordWrap = true,
          },
          selected = isOpen,
          ---@return boolean
          onActivate = function()
            open(not isOpen and ConditionTree.key(row.path) or nil)
            context.rebuild()
            return true
          end,
        }
      end

      if not isOpen then
        sheet.line(key, { summaryItem(ui, row.summary) }, false, height)
        return
      end

      -- The open rule's line follows what is typed below it, so it redraws on its own.
      local holder
      local element, holderUi = ui.isolate(
        ---@param scope H3UI.Scope
        ---@return openmw.ui.Layout
        function(scope)
          holder = scope.row { name = 'holder', children = { summaryItem(scope, row.summary) } }
          return holder
        end
      )
      sheet.line(key, { element }, false, height)

      if row.node.kind == 'own' then
        sheet.paragraph(StrFormat('%s_own', key), Text 'OwnConditionHelp', 'muted')
      elseif not ConditionTree.isGroup(row.node) then
        addFields(row, key, function()
          local node = ConditionTree.at(tree(), row.path)
          if not node then return end
          holderUi.setChildren(holder, { summaryItem(holderUi, ConditionTree.summary(node)) })
        end)
      end
      addActions(row, key)
    end

    local rows = ConditionTree.rows(root)
    for index = 1, #rows do
      local row = rows[index]
      if row.kind == 'condition' then
        -- A group's card stays open for what is in it, down to the line that adds to it.
        sheet.open()
        addCondition(row)
        if not ConditionTree.isGroup(row.node) then sheet.close() end
      else
        local target = ConditionTree.at(root, row.path)
        if target and target.kind == 'or' and #target.children == 0 then
          sheet.line('never', { ui.text { text = Text 'NoRulesNever', tone = 'muted' } })
        elseif #rows == 2 and rows[1].node.kind == 'and' then
          sheet.line('always', { ui.text { text = Text 'NoRules', tone = 'muted' } })
        end
        sheet.line(StrFormat('add%s', ConditionTree.key(row.path)), {
          Widgets.action(ui, {
            name = 'condition',
            label = Text 'AddRule',
            onActivate = function() pick(row.path, false) end,
          }),
          Widgets.action(ui, {
            name = 'group',
            label = Text 'AddGroup',
            onActivate = function()
              local target = ConditionTree.at(tree(), row.path)
              local inAny = target and target.kind == 'or'
              local group = inAny and PlaylistConditions.all {} or PlaylistConditions.any {}
              local added, path = ConditionTree.add(tree(), row.path, group)
              apply(added, ConditionTree.key(path))
            end,
          }),
        })
        if row.depth > 0 then sheet.close() end
      end
    end

    if session.conditionDiffers() then
      sheet.line('source', {
        Widgets.action(ui, {
          name = 'source',
          label = Text 'RestoreCondition',
          onActivate = function()
            session.restoreCondition()
            open(nil)
            context.changed()
            context.rebuild()
          end,
        }),
      }, true)
    end

    return {
      sheet.build {
        name = 'conditions',
        offset = offset,
        ---@param value number
        ---@return nil
        onScroll = function(value) offset = value end,
      },
    }
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function page.build(ui, size)
    if picking then return buildPicker(ui, size, picking) end

    local root = tree()
    local node = choosing and ConditionTree.at(root, choosing.path)
    if choosing and node then
      local fields = ConditionTree.fields(node)
      for index = 1, #fields do
        if fields[index].key == choosing.key then
          return buildChoices(ui, size, choosing.path, fields[index])
        end
      end
    end
    return buildTree(ui, size, root)
  end

  return page
end
