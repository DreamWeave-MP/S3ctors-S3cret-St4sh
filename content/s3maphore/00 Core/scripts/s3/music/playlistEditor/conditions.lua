---@module 'doc.s3maphoreTypes'
---@omw-context player

---The Conditions tab: when the playlist plays, one card a condition, and a card around each group.
---The one picked opens into its fields and what can be done with it.

local util = require 'openmw.util'

local ConditionTree = require 'scripts.s3.music.playlistEditor.conditionTree'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local MathMax, MathMin, StrFormat, StrMatch, TableRemove, ToString =
  math.max, math.min, string.format, string.match, table.remove, tostring

local UtilVector2 = util.vector2

local Registry = PlaylistConditions.registry

local NumberFieldWidth, TextFieldWidth = 90, 200
local LargestListField, RemoveWidth, SmallestListField = 260, 90, 120
local LabelWidth = 130
local ClearWidth, RowHeight, SearchHeight = 28, 20, 24

---@param items string[]
---@return boolean
local function isBlank(items)
  for index = 1, #items do
    if StrMatch(items[index], '%S') then return false end
  end
  return true
end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorPage
return function(context)
  local session = context.session

  ---@type string?
  local openKey
  -- What is typed into the lists of the open condition, blank lines and all.
  ---@type table<string, string[]>
  local drafts = {}
  ---@type { path: integer[], replace: boolean }?
  local picking
  local offset, pickerOffset, query = 0, 0, ''

  local page = {}

  ---@param key? string
  ---@return nil
  local function open(key)
    openKey, drafts = key, {}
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
  local function tree()
    return session.condition() --[[@as S3maphoreConditionNode]]
  end

  ---Put an edited tree in the working copy and draw it.
  ---@param root S3maphoreConditionNode
  ---@param key? string The condition to leave open.
  ---@return nil
  local function apply(root, key)
    session.setCondition(root)
    open(key)
    context.changed()
    context.rebuild()
  end

  ---@param path integer[]
  ---@param replace boolean
  ---@return nil
  local function pick(path, replace)
    picking, pickerOffset, query = { path = path, replace = replace }, 0, ''
    context.rebuild()
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@param target { path: integer[], replace: boolean }
  ---@return openmw.ui.LayoutOrElement[]
  local function buildPicker(ui, size, target)
    local items = {}
    for index = 1, #Registry.ordered do
      local spec = Registry.ordered[index]
      items[index] = { name = spec.id, label = spec.label, secondary = spec.category }
    end

    return {
      Widgets.line(ui, {
        name = 'picker',
        width = size.x,
        centered = true,
        children = {
          Widgets.action(ui, {
            name = 'cancel',
            label = 'Cancel',
            onActivate = function() page.cancel() end,
          }),
          ui.text {
            text = target.replace and 'Pick what to check instead.' or 'Pick what to check.',
          },
        },
      }),
      ui.searchableList {
        name = 'kinds',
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
        text = function(item) return StrFormat('%s %s', item.secondary, item.label) end,
        ---@param value string
        ---@return nil
        onQueryChange = function(value) query = value end,
        ---@param value number
        ---@return nil
        onScroll = function(value) pickerOffset = value end,
        ---@param _ H3UI.ListItemOptions
        ---@param index integer
        ---@return boolean
        onActivate = function(_, index)
          local node = ConditionTree.newNode(Registry.ordered[index])
          local root = tree()
          picking = nil
          if target.replace then
            apply(ConditionTree.replace(root, target.path, node), ConditionTree.key(target.path))
          else
            local added, path = ConditionTree.add(root, target.path, node)
            apply(added, ConditionTree.key(path))
          end
          return true
        end,
      },
    }
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  local function buildOpaque(ui, size)
    return {
      Widgets.caption(ui, 'This playlist decides when to play with its own Lua code.', size.x),
      Widgets.caption(ui, 'That code cannot be edited here, but it can be replaced.', size.x),
      Widgets.caption(ui, 'Reverting the playlist brings it back.', size.x),
      Widgets.line(ui, {
        name = 'opaque',
        width = size.x,
        centered = true,
        children = {
          Widgets.action(ui, {
            name = 'replace',
            label = 'Replace with conditions',
            onActivate = function() apply(PlaylistConditions.all {}) end,
          }),
        },
      }),
    }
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
      local function store(field, value)
        local updated, problem = ConditionTree.update(
          tree(),
          row.innerPath,
          ---@param node S3maphoreConditionNode
          ---@return nil
          function(node) field.store(node, value) end
        )
        if updated then session.setCondition(updated) end
        context.changed()
        redrawSummary()
        return problem
      end

      ---@param field S3maphoreConditionField
      ---@return nil
      local function addList(field)
        local items = drafts[field.key]
        if not items then
          items = {}
          for index = 1, #field.value do
            items[index] = field.value[index]
          end
          drafts[field.key] = items
        end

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

        local fieldName = StrFormat('%s_%s', key, field.key)
        sheet.line(fieldName, {
          Widgets.clipped(ui, field.label, LabelWidth),
          Widgets.action(ui, {
            name = 'addValue',
            label = 'Add value',
            onActivate = function()
              items[#items + 1] = ''
              context.rebuild()
            end,
          }),
          hintElement,
        })

        local listFieldWidth = MathMax(
          SmallestListField,
          MathMin(LargestListField, sheet.width() - LabelWidth - RemoveWidth - 2 * Widgets.Gap)
        )
        for index = 1, #items do
          local input, problem = Widgets.textField(ui, {
            name = 'value',
            value = items[index],
            width = listFieldWidth,
            problemWidth = 0,
            ---@param text string
            ---@return string?
            onChange = function(text)
              items[index] = text
              hintUi.setChildren(hintHolder, { hint(hintUi) })
              return store(field, items)
            end,
          })
          sheet.line(StrFormat('%s_%d', fieldName, index), {
            ui.spacer { width = LabelWidth, height = 1 },
            input,
            Widgets.action(ui, {
              name = 'remove',
              label = 'Remove',
              onActivate = function()
                TableRemove(items, index)
                store(field, items)
                context.rebuild()
              end,
            }),
            problem,
          })
        end
      end

      local fields = ConditionTree.fields(row.node)
      for index = 1, #fields do
        local field = fields[index]
        local name = StrFormat('%s_%s', key, field.key)
        local label = Widgets.clipped(ui, field.label, LabelWidth)

        if field.kind == 'list' then
          addList(field)
        elseif field.kind == 'boolean' then
          sheet.line(name, {
            label,
            ui.toggle {
              name = 'value',
              value = field.value,
              onLabel = 'Yes',
              offLabel = 'No',
              ---@param value boolean
              ---@return nil
              onChange = function(value) store(field, value) end,
            },
          })
        elseif field.kind == 'choice' then
          local labels, selected = {}, 1
          for choice = 1, #field.choices do
            local value = field.choices[choice]
            labels[choice] = field.labels and field.labels[value] or value
            if value == field.value then selected = choice end
          end
          sheet.line(name, {
            label,
            Widgets.selector(ui, {
              name = 'value',
              items = labels,
              selected = selected,
              ---@param choice integer
              ---@return nil
              onSelect = function(choice) store(field, field.choices[choice]) end,
            }),
          })
        else
          local fieldWidth = field.value ~= nil
              and ToString(field.value) ~= field.value
              and NumberFieldWidth
            or TextFieldWidth
          local input, problem = Widgets.textField(ui, {
            name = 'value',
            value = ToString(field.value),
            width = fieldWidth,
            problemWidth = MathMax(0, sheet.width() - LabelWidth - fieldWidth - 2 * Widgets.Gap),
            ---@param text string
            ---@return string?
            onChange = function(text)
              local value, reason = field.parse(text)
              if not reason then reason = store(field, value) end
              session.setInvalid(name, reason)
              context.changed()
              return reason
            end,
          })
          sheet.line(name, { label, input, problem })
        end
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
          label = toAny and 'Match any instead' or 'Match all instead',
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
          label = 'Replace',
          onActivate = function() pick(row.innerPath, true) end,
        })
      end
      actions[#actions + 1] = Widgets.action(ui, {
        name = 'negate',
        label = row.negated and 'Stop negating' or 'Negate',
        onActivate = function()
          apply(ConditionTree.negate(tree(), row.path), ConditionTree.key(row.path))
        end,
      })
      actions[#actions + 1] = Widgets.action(ui, {
        name = 'remove',
        label = #row.path == 0 and 'Remove all' or 'Remove',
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

      ---@param scope H3UI.Scope
      ---@param summary string
      ---@return openmw.ui.Layout
      local function summaryItem(scope, summary)
        return scope.listItem {
          name = 'summary',
          label = summary,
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
        sheet.line(key, { summaryItem(ui, row.summary) })
        return
      end

      -- The open condition's line follows what is typed below it, so it redraws on its own.
      local holder
      local element, holderUi = ui.isolate(
        ---@param scope H3UI.Scope
        ---@return openmw.ui.Layout
        function(scope)
          holder = scope.row { name = 'holder', children = { summaryItem(scope, row.summary) } }
          return holder
        end
      )
      sheet.line(key, { element })

      if not ConditionTree.isGroup(row.node) then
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
        if #rows == 2 and rows[1].node.kind == 'and' then
          sheet.line(
            'always',
            { ui.text { text = 'With no conditions, this always matches.', tone = 'muted' } }
          )
        end
        sheet.line(StrFormat('add%s', ConditionTree.key(row.path)), {
          Widgets.action(ui, {
            name = 'condition',
            label = '+ Condition',
            onActivate = function() pick(row.path, false) end,
          }),
          Widgets.action(ui, {
            name = 'group',
            label = '+ Group',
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

    if session.hasSource() then
      sheet.line('source', {
        Widgets.action(ui, {
          name = 'source',
          label = 'Use the playlist\'s own condition',
          onActivate = function()
            session.setCondition(nil)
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

    local root = session.condition()
    if not root then return buildOpaque(ui, size) end
    return buildTree(ui, size, root)
  end

  return page
end
