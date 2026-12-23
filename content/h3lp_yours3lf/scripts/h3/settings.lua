---@omw-context menu

---H3UI's own appearance settings: one group, drawn by H3UI and by the engine's settings page.
---@module 'scripts.h3.settings'

local storage = require 'openmw.storage'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

require 'scripts.h3.ui'
local appearance = require 'scripts.h3.ui.appearance'
local appearanceChoices = require 'scripts.h3.ui.appearanceChoices'
local settingsPages = require 'scripts.h3.settingsPage.pages'

local StrFormat, UiAlignment, UtilVector2 = string.format, ui.ALIGNMENT, util.vector2

local SectionKey, DebugKey = 'SettingsPlayerH3UI', 'enableDebugHotkeys'

local ArrowsWidth, ChoiceWidth, ColorWidth, SwatchWidth = 70, 240, 140, 32
local FramePadding, SwatchGap = 3, 6

appearance.currentThemeId()
local Palette = appearance.morrowindPalette()

---@param key string
---@param default string
---@param renderer string
---@param name string
---@param dependsOn? string[]
---@return H3UI.SettingsFieldOptions
local function choiceField(key, default, renderer, name, dependsOn)
  local choice = appearanceChoices[key]

  return {
    key = key,
    kind = 'custom',
    name = StrFormat('%sName', name),
    description = StrFormat('%sDescription', name),
    default = default,
    renderer = renderer,
    width = ChoiceWidth,
    dependsOn = dependsOn,
    get = choice.current,
    set = choice.select,
    isDefault = function() return choice.current() == default end,
    build = function(control)
      local items, selected = choice.items(), 1
      for index = 1, #items do
        if items[index].value == control.value then selected = index end
      end

      return control.ui.selector {
        items = items,
        selected = selected,
        events = control.events,
        -- The arrows stay where they are when the choice changes.
        labelProps = {
          autoSize = false,
          size = UtilVector2(control.width - ArrowsWidth, control.height),
          textAlignH = UiAlignment.Center,
          textAlignV = UiAlignment.Center,
        },
        onSelect = function(_, item) control.set(item.value) end,
      }
    end,
  }
end

---@param key string
---@param name string
---@param default number
---@param min number
---@param max number
---@param step number
---@param integer boolean
---@return H3UI.SettingsFieldOptions
local function numberField(key, name, default, min, max, step, integer)
  return {
    key = key,
    kind = 'numberInput',
    name = StrFormat('%sName', name),
    description = StrFormat('%sDescription', name),
    default = default,
    min = min,
    max = max,
    step = step,
    integer = integer,
  }
end

---@param key string
---@return H3UI.SettingsFieldOptions
local function colorField(key)
  return {
    key = key,
    kind = 'custom',
    name = StrFormat('H3UIColor_%s_Name', key),
    default = Palette[key],
    renderer = 'H3UIColor',
    argument = { key = key },
    width = ColorWidth,
    get = appearance.normalizeHex,
    set = function(value, store) appearance.setColor(key, value, store) end,
    -- The colors of a theme are its own; only the custom one has any to put back.
    isDefault = function()
      return appearance.currentThemeId() ~= appearance.customThemeId
        or appearance.normalizeHex(storage.playerSection(SectionKey):get(key)) == Palette[key]
    end,
    build = function(control)
      local fieldWidth = control.width - SwatchWidth - SwatchGap

      return control.ui.row {
        gap = SwatchGap,
        props = { arrange = UiAlignment.Center },
        children = {
          control.ui.image {
            resource = appearance.token 'texture.white',
            props = {
              size = UtilVector2(SwatchWidth, control.height),
              color = appearance.color(control.value),
            },
          },
          control.ui.box {
            name = 'frame',
            padding = FramePadding,
            props = { size = UtilVector2(fieldWidth, control.height) },
            children = {
              control.ui.textInput {
                name = 'value',
                text = control.value,
                events = control.events,
                props = {
                  autoSize = false,
                  size = UtilVector2(
                    fieldWidth - 2 * FramePadding,
                    control.height - 2 * FramePadding
                  ),
                },
                onCommit = function(text)
                  local hex = appearance.normalizeHex(text)
                  if hex and hex ~= control.value then return control.set(hex) end
                  if text ~= control.value then control.redraw() end
                end,
              },
            },
          },
        },
      }
    end,
  }
end

local fields = {
  choiceField('theme', 'morrowind', 'H3UITheme', 'H3UITheme'),

  { kind = 'header', name = 'H3UIFramesHeader' },
  choiceField(
    'chromeSource',
    appearance.defaultChromeSource,
    'H3UIChromeSource',
    'H3UIChromeSource'
  ),
  choiceField(
    'chromeMaterialFamily',
    appearance.defaultMaterialFamily,
    'H3UIMaterialFamily',
    'H3UIChromeMaterialFamily'
  ),
  choiceField(
    'chromeMaterial',
    appearance.defaultMaterial,
    'H3UIMaterial',
    'H3UIChromeMaterial',
    { 'chromeMaterialFamily' }
  ),
  numberField(
    'menuTransparency',
    'H3UIMenuTransparency',
    appearance.defaultMenuTransparency,
    0,
    1,
    0.05,
    false
  ),
  numberField(
    'chromeTransparency',
    'H3UIChromeTransparency',
    appearance.defaultChromeTransparency,
    0,
    1,
    0.05,
    false
  ),

  { kind = 'header', name = 'H3UITextHeader' },
  numberField(
    'textSizeNormal',
    'H3UITextSizeNormal',
    appearance.defaultNormalTextSize,
    1,
    100,
    1,
    true
  ),
  numberField(
    'textSizeHeader',
    'H3UITextSizeHeader',
    appearance.defaultHeaderTextSize,
    1,
    100,
    1,
    true
  ),

  { kind = 'header', name = 'H3UIColorsHeader', description = 'H3UIColorsHeaderDescription' },
}

for index = 1, #appearance.colorKeys do
  fields[#fields + 1] = colorField(appearance.colorKeys[index])
end

fields[#fields + 1] = { kind = 'header', name = 'H3UIAuthorsHeader' }
fields[#fields + 1] = {
  key = DebugKey,
  kind = 'toggle',
  name = 'H3UIDebugHotkeysName',
  description = 'H3UIDebugHotkeysDescription',
  default = false,
}
-- H3UI's page has a button for this in the group's heading.
fields[#fields + 1] = {
  key = 'reset',
  kind = 'engine',
  renderer = 'H3UIReset',
  name = 'H3UIResetName',
  description = 'H3UIResetDescription',
  default = false,
}

settingsPages.register {
  key = 'H3UI',
  l10n = 'H3',
  name = 'H3UIAppearancePageName',
  searchHints = 'H3 appearance theme palette colors chrome borders text size transparency',
  enginePage = 'H3UIPageName',
  description = 'H3UIPageDescription',
  groups = {
    {
      key = SectionKey,
      l10n = 'H3',
      name = 'H3UIAppearanceName',
      description = 'H3UIAppearanceDescription',
      fields = fields,
      reset = function()
        appearance.reset()
        storage.playerSection(SectionKey):set(DebugKey, false)
      end,
    },
  },
}
