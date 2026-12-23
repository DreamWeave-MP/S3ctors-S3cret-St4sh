---@omw-context menu

---Settings pages a mod registers from its description: the groups go to the engine's settings
---interface, which owns their defaults and how long they are stored, and the page itself is
---drawn by H3UI and listed with the engine's other script settings pages.
---@module 'scripts.h3.settingsPage.pages'

local I = require 'openmw.interfaces'
local async = require 'openmw.async'
local core = require 'openmw.core'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local H3UI = require 'scripts.h3.ui'
local appearance = require 'scripts.h3.ui.appearance'
local settingsDescription = require 'scripts.h3.settingsPage.description'

local Error, MathFloor, MathMax, PCall, StrFormat, ToString, Type =
  error, math.floor, math.max, pcall, string.format, tostring, type

local AsyncCallback, L10n, UiCreate, UtilVector2 =
  async.callback, core.l10n, ui.create, util.vector2

local Describe, EngineGroup, IsDescribed =
  settingsDescription.describe, settingsDescription.engineGroup, settingsDescription.isDescribed

---@type H3UI.RegisteredSettingsPage[]
local Pages = {}
---@type table<string, boolean>
local PageKeys = {}

-- The options window opens at this share of the screen unless the player has resized it. Its
-- list of pages, its borders and its scroll bar take this many pixels of its width, and its
-- title, tabs and button this many of its height. Nothing tells a script what size the window
-- has now.
local WindowShare, ChromeAcross, ChromeDown = 0.8, 370, 150
local SmallestPage = UtilVector2(480, 320)

---The room a page has in the options window as it first opens. The page scrolls its own rows:
---the window's scroll view does not hear the wheel over a page a script drew, and comes into
---play only once the player has made the window smaller than this.
---@param minWidth? number
---@return openmw.util.Vector2
local function pageSize(minWidth)
  -- A layer is as large as the screen is in the interface's own pixels, whatever its scale.
  local layers, screen = ui.layers, nil
  for index = 1, #layers do
    local layer = layers[index]
    if not screen or layer.name == 'Windows' then screen = layer.size end
  end
  screen = screen or ui.screenSize()

  return UtilVector2(
    MathMax(minWidth or SmallestPage.x, MathFloor(screen.x * WindowShare) - ChromeAcross),
    MathMax(SmallestPage.y, MathFloor(screen.y * WindowShare) - ChromeDown)
  )
end

---@param page H3UI.RegisteredSettingsPage
---@return openmw.ui.Layout
local function layoutOf(page)
  return page.ui.settingsPage {
    groups = page.groups,
    size = page.size or pageSize(page.minWidth),
    events = page.events,
    controlEvents = page.events,
    offset = page.offset,
    onScroll = function(offset) page.offset = offset end,
    followFocus = function(follow) page.follow = follow end,
  }
end

---@param page H3UI.RegisteredSettingsPage
---@return nil
local function create(page)
  page.element = UiCreate(layoutOf(page))
  page.options = { name = page.name, searchHints = page.searchHints, element = page.element }
  ui.registerSettingsPage(page.options)
end

---Starting or loading a game empties the engine's queue of pending interface work, and a page
---made just before that is never built; see the input page. Every change of game state replaces
---each page.
---@return nil
local function rebuild()
  for index = 1, #Pages do
    local page = Pages[index]
    ui.removeSettingsPage(page.options)
    page.element:destroy()
    create(page)

    if page.surface.isOpen() then page.surface.close() end
    page.surface.refresh()
  end
end

---Lay a page out again where it stands. The element stays: the options window may be showing it,
---and shows nothing once the page it had chosen is taken off its list.
---@param page H3UI.RegisteredSettingsPage
---@return nil
local function redraw(page)
  ---@diagnostic disable-next-line: inject-field
  page.element.layout = layoutOf(page)
  page.element:update()
  page.surface.refresh()
end

---The options window keeps its share of a screen that changes size, so each page is laid out
---again for the room it has now.
---@return nil
local function resize()
  for index = 1, #Pages do
    if not Pages[index].size then redraw(Pages[index]) end
  end
end

-- The theme the pages were last drawn with.
local drawnTheme

---A page may be on screen while the theme it is drawn with changes, H3UI's own above all.
---@return nil
local function followTheme()
  local theme = appearance.current()
  if theme == drawnTheme then return end

  drawnTheme = theme
  for index = 1, #Pages do
    redraw(Pages[index])
  end
end

---@param options H3UI.SettingsPageRegistration
---@param field string
---@return nil
local function requireText(options, field)
  if Type(options[field]) ~= 'string' or options[field] == '' then
    Error(StrFormat('H3 UI settings page %s: no %s', ToString(options.key), field), 0)
  end
end

---Register a mod's settings: each group with the engine, and one H3UI page that shows them all.
---@param options H3UI.SettingsPageRegistration
---@return nil
local function register(options)
  if Type(options) ~= 'table' then Error('H3 UI settings page options must be a table', 0) end
  if Type(options.key) ~= 'string' or options.key == '' then
    Error('H3 UI settings page has no key', 0)
  end
  requireText(options, 'l10n')
  requireText(options, 'name')
  if PageKeys[options.key] then
    Error(StrFormat('H3 UI settings page %s is registered already', options.key), 0)
  end
  if Type(options.groups) ~= 'table' or #options.groups == 0 then
    Error(StrFormat('H3 UI settings page %s: no groups', options.key), 0)
  end

  local groups = {}
  for index = 1, #options.groups do
    local group = options.groups[index]
    if not IsDescribed(group) then
      ---@cast group H3UI.SettingsGroupOptions
      group = Describe(group)
    end
    groups[index] = group --[[@as H3UI.SettingsGroupDescription]]
  end

  -- The engine refuses a section that is registered already, so a group has one set of defaults.
  for index = 1, #groups do
    local group = groups[index]
    local engineGroup = EngineGroup(group, options.key, index - 1)
    local ok, problem = true, nil
    if #engineGroup.settings > 0 then
      ok, problem = PCall(I.Settings.registerGroup, engineGroup)
    end
    if not ok then
      Error(
        StrFormat('H3 UI settings page %s: group %s: %s', options.key, group.key, ToString(problem)),
        0
      )
    end
  end

  local names, enginePage = L10n(options.l10n), options.enginePage
  if enginePage then
    I.Settings.registerPage {
      key = options.key,
      l10n = options.l10n,
      name = Type(enginePage) == 'string' and enginePage or options.name,
      description = options.description,
    }
  end

  ---@type H3UI.RegisteredSettingsPage
  local page
  -- The page is a surface for intents only while the pointer rests on it: nothing else says a
  -- settings page is on screen, and one that is not must never act on a stray Activate.
  local events = {
    focusGain = AsyncCallback(async, function()
      if page.surface and not page.surface.isOpen() then page.surface.open() end
    end),
    focusLoss = AsyncCallback(async, function()
      if page.surface and page.surface.isOpen() then page.surface.close() end
    end),
  }
  ---@diagnostic disable-next-line: missing-fields
  page = {
    key = options.key,
    name = names(options.name),
    searchHints = options.searchHints,
    groups = groups,
    size = options.size,
    minWidth = options.minWidth,
    events = events,
  }
  page.ui = H3UI.scope { element = function() return page.element end }

  drawnTheme = drawnTheme or appearance.current()
  create(page)
  page.surface = page.ui.surface {
    onFocus = function(layout) page.follow(layout) end,
  }
  page.surface.close()

  Pages[#Pages + 1], PageKeys[options.key] = page, true
end

return {
  onFrame = followTheme,
  onStateChanged = rebuild,
  onViewportResized = resize,
  register = register,
}
