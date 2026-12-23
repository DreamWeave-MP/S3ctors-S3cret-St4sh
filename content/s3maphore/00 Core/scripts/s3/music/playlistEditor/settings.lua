---@module 'doc.s3maphoreTypes'
---@omw-context player

---The Settings view: what goes for all music, in groups, and the keys. A change counts at once.

local async = require 'openmw.async'
local input = require 'openmw.input'
local openmwUi = require 'openmw.ui'
local storage = require 'openmw.storage'
local util = require 'openmw.util'

local Keys = require 'scripts.s3.music.keys'
local SettingList = require 'scripts.s3.music.settingList'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local AsyncCallback, MathHuge, MathMax, Next, SetMetatable, StrFormat, ToNumber, Type =
  async.callback, math.huge, math.max, next, setmetatable, string.format, tonumber, type

local UiAlignment = openmwUi.ALIGNMENT
local UtilClamp, UtilVector2 = util.clamp, util.vector2

local FieldWidth = 90
-- The keys come after the groups of settings.
local KeysGroup = #SettingList + 1
local LeftButton, RightButton = 1, 3
-- The parts of the page of keys, by what is pressed.
local Devices = {
  { label = Text 'Keyboard', prompt = Text 'PressKey' },
  { label = Text 'Controller', prompt = Text 'PressButton' },
}

---@type table<string, openmw.storage.MutableStorageSection>
local Sections = {}
for index = 1, #SettingList do
  local name = SettingList[index].section
  Sections[name] = Sections[name] or storage.playerSection(name)
end

---@param setting S3maphoreSetting
---@return string
local function labelOf(setting) return Text(StrFormat('Setting_%s', setting.key)) end

---@param group S3maphoreSettingGroup
---@param setting S3maphoreSetting
---@return any
local function valueOf(group, setting)
  local value = Sections[group.section]:get(setting.key)
  if value == nil then return setting.default end
  return value
end

---What says more about a setting.
---@param setting S3maphoreSetting
---@return string
local function helpOf(setting) return Text(StrFormat('Setting_%s_Help', setting.key)) end

---A value as it is shown and typed.
---@param group S3maphoreSettingGroup
---@param setting S3maphoreSetting
---@return string
local function shownValue(group, setting)
  local value = valueOf(group, setting)
  return StrFormat('%g', setting.isShare and value * 100 or value)
end

---@param group S3maphoreSettingGroup
---@param setting S3maphoreSetting
---@param text string
---@return number? value
---@return string? problem
local function parse(group, setting, text)
  local value = ToNumber(text)
  if not value or value ~= value then return nil, Text 'ProblemNumber' end
  if setting.max and (value < 0 or value > setting.max) then
    return nil, Text('ProblemUpTo', { most = StrFormat('%d', setting.max) })
  end
  if value < 0 then return nil, Text 'ProblemNegative' end
  if setting.isWhole and value % 1 ~= 0 then return nil, Text 'ProblemWhole' end

  local section = Sections[group.section]
  local shortest = setting.shortest and section:get(setting.shortest)
  local longest = setting.longest and section:get(setting.longest)
  if shortest and value < shortest or longest and value > longest then
    return nil, Text 'ProblemRange'
  end
  return setting.isShare and value / 100 or value
end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorSettings
return function(context)
  local open, offset = 1, 0
  -- What is wrong with what was typed, by setting.
  ---@type table<string, string>
  local problems = {}
  -- What the next key or button is for.
  ---@type { slot: S3maphoreKeySlot, trigger: S3maphoreKeyTrigger }?
  local picking
  -- Whether one was just picked: the same press pulls its trigger too.
  local justPicked = false
  -- The music can be switched on and off elsewhere.
  ---@type boolean?
  local shownMusic

  -- The bottom of the page says more about what the pointer is on, or else about what has focus.
  ---@type string?, string?
  local pointed, focused
  ---@type table<openmw.ui.Layout, string>
  local helpOfControl = SetMetatable({}, { __mode = 'k' })
  local function showHelp() end

  local view = {}

  ---@return nil
  function view.reset()
    offset, problems, picking, pointed, focused = 0, {}, nil, nil, nil
  end

  ---Follow the control that has focus.
  ---@param layout? openmw.ui.Layout
  ---@return nil
  function view.onFocus(layout)
    local help = layout and helpOfControl[layout]
    if help == focused then return end
    pointed, focused = nil, help
    showHelp()
  end

  ---Explain a line while the pointer is on it or one of its controls has focus.
  ---@param line openmw.ui.Layout
  ---@param help string
  ---@param controls openmw.ui.Layout[]
  ---@return nil
  local function explain(line, help, controls)
    for index = 1, #controls do
      helpOfControl[controls[index]] = help
    end
    line.events = {
      focusGain = AsyncCallback(async, function()
        pointed = help
        showHelp()
      end),
      focusLoss = AsyncCallback(async, function()
        if pointed == help then pointed = nil end
        showHelp()
      end),
    }
  end

  ---The place for the explanations, with room for the longest of them.
  ---@param ui H3UI.Scope
  ---@param width number
  ---@param texts string[]
  ---@return openmw.ui.Element
  ---@return number height
  local function buildHelp(ui, width, texts)
    local textSize, lines = Widgets.textSize(ui), 1
    for index = 1, #texts do
      lines = MathMax(lines, Widgets.lineCount(texts[index], width, textSize))
    end

    local height = lines * textSize
    local label
    local element, scope = ui.isolate(
      ---@param helpUi H3UI.Scope
      ---@return openmw.ui.Layout
      function(helpUi)
        label = helpUi.text {
          name = 'help',
          text = pointed or focused or '',
          props = {
            autoSize = false,
            multiline = true,
            size = UtilVector2(width, height),
            textAlignH = UiAlignment.Center,
            wordWrap = true,
          },
        }
        return label
      end
    )
    ---@return nil
    function showHelp()
      local text = pointed or focused or ''
      if label.props.text == text then return end
      label.props.text = text
      scope.invalidate()
    end
    return element, height
  end

  ---@return boolean
  function view.isPickingKey() return picking ~= nil or justPicked end

  ---@return boolean
  function view.cancel()
    if not picking then return false end
    picking = nil
    context.rebuild()
    return true
  end

  ---Called every frame.
  ---@return nil
  function view.follow()
    justPicked = false
    if shownMusic ~= nil and shownMusic ~= Sections.SettingsS3Music:get 'MusicEnabled' then
      context.rebuild()
    end
  end

  ---@param device H3UI.InputBindingDevice
  ---@param button integer
  ---@return boolean taken
  function view.onPress(device, button)
    if not picking then return false end
    -- These two leave the mode the window is in, which cancels.
    if
      device == 'keyboard' and button == input.KEY.Escape
      or device == 'controller' and button == input.CONTROLLER_BUTTON.B
    then
      return true
    end
    if device == 'mouse' and (button == LeftButton or button == RightButton) then return false end

    local slot, trigger = picking.slot, picking.trigger
    if (device == 'controller') ~= (slot.device == 'controller') then return true end

    local other = Keys.takenBy(slot, device, button)
    if other then
      openmwUi.showMessage(Text('ProblemKeyTaken', { name = Text(other.name) }))
      return true
    end

    Keys.bind(trigger, slot, device, button)
    picking, justPicked = nil, true
    context.rebuild()
    return true
  end

  ---Whether everything in the open group is as it came.
  ---@return boolean
  local function isDefault()
    if open == KeysGroup then return Keys.areDefault() end
    local group = SettingList[open]
    for index = 1, #group.settings do
      local setting = group.settings[index]
      if valueOf(group, setting) ~= setting.default then return false end
    end
    return true
  end

  ---@return nil
  local function restore()
    if open == KeysGroup then
      Keys.restore()
    else
      local group = SettingList[open]
      for index = 1, #group.settings do
        local setting = group.settings[index]
        Sections[group.section]:set(setting.key, setting.default)
      end
    end
    problems, picking = {}, nil
    context.rebuild()
  end

  ---@param index integer
  ---@return string
  local function groupName(index)
    return Text(index == KeysGroup and 'SettingsKeys' or SettingList[index].name)
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function view.buildList(ui, size)
    local children = {}
    for index = 1, KeysGroup do
      children[index] = ui.listItem {
        name = StrFormat('group%d', index),
        label = groupName(index),
        labelProps = { autoSize = false, size = UtilVector2(size.x, Widgets.textSize(ui)) },
        selected = index == open,
        props = { autoSize = false, size = UtilVector2(size.x, Widgets.textSize(ui) + 4) },
        ---@return boolean
        onActivate = function()
          view.reset()
          open = index
          context.rebuildList()
          context.rebuild()
          return true
        end,
      }
    end
    return { ui.column { name = 'groups', gap = Widgets.ListGap, children = children } }
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function view.buildHeader(ui, size)
    ---@param name string
    ---@param child openmw.ui.LayoutOrElement
    ---@return openmw.ui.Layout
    local function line(name, child)
      return Widgets.line(
        ui,
        { name = name, width = size.x, centered = true, children = { child } }
      )
    end

    local _, problem = Next(problems)
    return {
      line('title', ui.text { role = 'title', text = groupName(open) }),
      line(
        'actions',
        Widgets.action(ui, {
          name = 'reset',
          label = Text 'SettingsReset',
          enabled = problem ~= nil or not isDefault(),
          onActivate = restore,
        })
      ),
      line('problem', ui.text { text = problem or '', tone = 'negative' }),
    }
  end

  ---@param ui H3UI.Scope
  ---@param sheet S3maphorePlaylistEditorSheet
  ---@param group S3maphoreSettingGroup
  ---@return nil
  local function addSettings(ui, sheet, group)
    local section, shown, labels = Sections[group.section], {}, {}
    local isNeeded = {}
    for index = 1, #group.settings do
      local setting = group.settings[index]
      if setting.needs then isNeeded[setting.needs] = true end
      if not setting.needs or section:get(setting.needs) then
        shown[#shown + 1], labels[#labels + 1] = setting, labelOf(setting)
      end
    end
    local labelWidth = Widgets.widestLabel(ui, labels).size.x

    ---Move a number up or down, as far as it goes.
    ---@param setting S3maphoreSetting
    ---@param change number
    ---@return nil
    local function step(setting, change)
      local least = setting.shortest and section:get(setting.shortest) or 0
      local most = setting.longest and section:get(setting.longest) or setting.max or MathHuge
      local value = UtilClamp(ToNumber(shownValue(group, setting)) + change, least, most)
      problems[setting.key] = nil
      section:set(setting.key, setting.isShare and value / 100 or value)
      context.rebuild()
    end

    ---@param setting S3maphoreSetting
    ---@return openmw.ui.Layout[]
    local function controls(setting)
      local value = valueOf(group, setting)
      if setting.key == 'MusicEnabled' then shownMusic = value end

      if Type(value) == 'boolean' then
        local toggle = ui.toggle {
          name = 'value',
          value = value,
          onLabel = Text 'Status_On',
          offLabel = Text 'Status_Off',
          labelProps = Widgets.widestLabel(ui, { Text 'Status_On', Text 'Status_Off' }),
          ---@param on boolean
          ---@return nil
          onChange = function(on)
            if setting.key == 'MusicEnabled' then shownMusic = on end
            section:set(setting.key, on)
            if isNeeded[setting.key] then
              context.rebuild()
            else
              context.rebuildHeader()
            end
          end,
        }
        return { toggle }
      end

      local field = Widgets.textField(ui, {
        name = 'value',
        value = shownValue(group, setting),
        width = FieldWidth,
        problemWidth = 0,
        ---@param text string
        ---@return nil
        onChange = function(text)
          local number, problem = parse(group, setting, text)
          problems[setting.key] = problem
          if number then section:set(setting.key, number) end
          context.rebuildHeader()
        end,
      })

      ---@param name string
      ---@param label string
      ---@param change number
      ---@return openmw.ui.Layout
      local function stepper(name, label, change)
        return Widgets.action(ui, {
          name = name,
          label = label,
          labels = { '-', '+' },
          onActivate = function() step(setting, change) end,
        })
      end
      return { stepper('less', '-', -setting.step), field, stepper('more', '+', setting.step) }
    end

    sheet.open()
    for index = 1, #shown do
      local setting = shown[index]
      local parts = controls(setting)
      local children = { Widgets.clipped(ui, labels[index], labelWidth) }
      for part = 1, #parts do
        children[part + 1] = parts[part]
      end
      explain(sheet.line(setting.key, children), helpOf(setting), parts)
    end
    sheet.close()
  end

  ---@param ui H3UI.Scope
  ---@param sheet S3maphorePlaylistEditorSheet
  ---@return nil
  local function addKeys(ui, sheet)
    local names, keyLabels = {}, { Text 'PressKey', Text 'PressButton', Text 'KeyNone' }
    for index = 1, #Keys.all do
      names[index] = Text(Keys.all[index].name)
      local slots = Keys.all[index].slots
      for slotIndex = 1, #slots do
        keyLabels[#keyLabels + 1] = Keys.slotLabel(slots[slotIndex])
      end
    end
    local nameWidth = Widgets.widestLabel(ui, names).size.x

    for deviceIndex = 1, #Devices do
      local device = Devices[deviceIndex]
      sheet.open()
      sheet.paragraph(StrFormat('device%d', deviceIndex), device.label, 'muted')
      for index = 1, #Keys.all do
        local trigger = Keys.all[index]
        local slot = trigger.slots[deviceIndex]
        local isPicking = picking ~= nil and picking.slot == slot
        local pick = Widgets.action(ui, {
          name = 'pick',
          label = isPicking and device.prompt or Keys.slotLabel(slot) or Text 'KeyNone',
          labels = keyLabels,
          tone = isPicking and 'link' or nil,
          onActivate = function()
            picking = { slot = slot, trigger = trigger }
            context.rebuild()
          end,
        })
        local clear = Widgets.action(ui, {
          name = 'clear',
          label = 'X',
          enabled = Keys.canClear(trigger, slot),
          onActivate = function()
            Keys.bind(trigger, slot)
            picking = nil
            context.rebuild()
          end,
        })
        local children = { Widgets.clipped(ui, names[index], nameWidth), pick, clear }
        explain(sheet.line(slot.id, children), Text(trigger.help), { pick, clear })
      end
      sheet.close()
    end
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function view.buildBody(ui, size)
    shownMusic, problems = nil, {}
    local helps = {}
    local group = SettingList[open]
    for index = 1, group and #group.settings or 0 do
      helps[index] = helpOf(group.settings[index])
    end
    for index = 1, group and 0 or #Keys.all do
      helps[index] = Text(Keys.all[index].help)
    end
    local help, helpHeight = buildHelp(ui, size.x, helps)

    local sheet = Widgets.sheet(ui, UtilVector2(size.x, size.y - helpHeight - Widgets.Gap))
    if open == KeysGroup then
      addKeys(ui, sheet)
    else
      addSettings(ui, sheet, group)
    end
    return {
      sheet.build {
        name = 'settings',
        offset = offset,
        ---@param value number
        ---@return nil
        onScroll = function(value) offset = value end,
      },
      help,
    }
  end

  return view
end
