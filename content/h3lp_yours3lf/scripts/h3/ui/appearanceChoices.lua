---@omw-context menu|player

---What each appearance setting that is picked from a list offers. The engine's settings page and
---H3UI's own both draw these.
---@module 'scripts.h3.ui.appearanceChoices'

local core = require 'openmw.core'

local appearance = require 'scripts.h3.ui.appearance'

local StrFormat = string.format

local L10n = core.l10n 'H3'

---@return H3UI.StringSelectorItem[]
local function themes()
  local items, entries = {}, appearance.themeEntries()
  for index = 1, #entries do
    items[index] = { label = entries[index].name, value = entries[index].id }
  end
  items[#items + 1] = { label = L10n 'H3UIThemeCustom', value = appearance.customThemeId }

  return items
end

---@return H3UI.StringSelectorItem[]
local function chromeSources()
  return {
    { label = L10n 'H3UIChromeSourceAuto', value = 'auto' },
    { label = L10n 'H3UIChromeSourceTheme', value = 'theme' },
    { label = L10n 'H3UIChromeSourceH3UI', value = 'h3ui' },
  }
end

---@param format string The localisation key of a value.
---@param values string[]
---@return H3UI.StringSelectorItem[]
local function named(format, values)
  local items = {}
  for index = 1, #values do
    items[index] = { label = L10n(StrFormat(format, values[index])), value = values[index] }
  end

  return items
end

---@param value string
---@param store fun(value: string)
---@return nil
local function plain(value, store) store(value) end

---@type table<string, H3UI.AppearanceChoice>
return {
  theme = {
    items = themes,
    current = appearance.currentThemeId,
    select = appearance.selectTheme,
  },
  chromeSource = {
    items = chromeSources,
    current = appearance.chromeSource,
    select = plain,
  },
  chromeMaterialFamily = {
    items = function() return named('H3UIChromeMaterialFamily_%s', appearance.materialFamilies()) end,
    current = appearance.chromeMaterialFamily,
    select = appearance.selectMaterialFamily,
  },
  -- What is offered follows the family.
  chromeMaterial = {
    items = function()
      return named(
        'H3UIChromeMaterial_%s',
        appearance.materialStems(appearance.chromeMaterialFamily())
      )
    end,
    current = appearance.chromeMaterial,
    select = plain,
  },
}
