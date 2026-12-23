---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlist editor window: a list of playlists beside the one being edited. The list, the header
---and the page each redraw on their own.

local Interfaces = require 'openmw.interfaces'
local core = require 'openmw.core'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local Dialog = require 'scripts.s3.music.playlistEditor.dialog'
local MusicManager = require 'scripts.s3.music.musicManager'
local PlaylistSets = require 'scripts.s3.music.playlistSets'
local Tooltip = require 'scripts.s3.music.playlistEditor.tooltip'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'
local makeAddons = require 'scripts.s3.music.playlistEditor.addons'
local makeConditions = require 'scripts.s3.music.playlistEditor.conditions'
local makePlaylistList = require 'scripts.s3.music.playlistEditor.playlistList'
local makeProperties = require 'scripts.s3.music.playlistEditor.properties'
local makeSession = require 'scripts.s3.music.playlistEditor.session'
local makeTracks = require 'scripts.s3.music.playlistEditor.tracks'

local MathFloor, MathMax, MathMin, StrFormat, StrMatch =
  math.floor, math.max, math.min, string.format, string.match

local UiLayers, UtilClamp, UtilVector2 = ui.layers, util.clamp, util.vector2

local Layer = 'Windows'
local Gap, LineHeight = Widgets.Gap, Widgets.LineHeight

-- What the window's frame, caption and padding take from its size.
local ChromeWidth, ChromeHeight = 32, 52
local LargestSize, SmallestSize = UtilVector2(1100, 760), UtilVector2(720, 400)
local HeaderHeight = 4 * LineHeight + 3 * Gap
local NameFieldWidth = 220

local NewCategories = { 'Explore', 'Battle', 'Special' }
local TabNames = { 'Conditions', 'Tracks', 'Properties' }
local ViewNames = { 'Playlists', 'Add-ons' }
local AddonsView = 2

local PlaylistEditor = {}

local session = makeSession(Catalog)

local ready = false

---@type openmw.ui.Element?
local element
---@type H3UI.Scope?
local rootScope
---@type H3UI.Surface?
local surface
---@type openmw.ui.Layout
local panes
---@type table<'body'|'header'|'list', S3maphorePlaylistEditorPane>
local pane = {}

-- Where the player left the window, for the next time it opens.
---@type openmw.util.Vector2?
local windowPosition
---@type openmw.util.Vector2?
local windowSize

local tab, view = 1, 1
---@type 'new'|'export'?
local mode
---@type string?
local exported
local newName, newCategory = '', 1
---@type string?
local failure

---@type S3maphorePlaylistEditorContext
local context = {
  session = session,
  changed = function() end,
  rebuild = function() end,
  rebuildList = function() end,
  refocus = function() end,
  select = function() end,
  show = function() end,
  startNew = function() end,
}

local addons = makeAddons(context)
local playlistList = makePlaylistList(context)
---@type S3maphorePlaylistEditorPage[]
local pages = { makeConditions(context), makeTracks(context), makeProperties(context) }

---@return nil
local function resetPages()
  for index = 1, #pages do
    pages[index].reset()
  end
  mode, exported, failure = nil, nil, nil
end

---A part of the window with an Element of its own. Building it again replaces what is in it.
---@param parent H3UI.Scope
---@param name string
---@param size openmw.util.Vector2
---@param build fun(scope: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@return S3maphorePlaylistEditorPane
local function makePane(parent, name, size, build)
  local paneElement, paneScope = parent.isolate(
    ---@param scope H3UI.Scope
    ---@return openmw.ui.Layout
    function(scope)
      return scope.column {
        name = name,
        props = { autoSize = false, size = size },
        gap = Gap,
        children = {},
      }
    end
  )

  ---@type H3UI.Scope?
  local content

  ---@return nil
  local function rebuild()
    -- What it explains may be about to go, and would not say that the pointer left.
    Tooltip.hide()
    local previous = content
    content = paneScope.child { element = function() return paneElement end }
    paneScope.setChildren(paneElement.layout, build(content, size))
    if previous then previous.destroy() end
  end

  rebuild()
  return { element = paneElement, destroy = paneScope.destroy, rebuild = rebuild }
end

---@return nil
local function rebuildHeader()
  if pane.header then pane.header.rebuild() end
end

---@return nil
function context.rebuildList()
  if pane.list then pane.list.rebuild() end
end

---@return nil
function context.rebuild()
  session.clearInvalid()
  if pane.body then pane.body.rebuild() end
  rebuildHeader()
end

-- What the header last showed, so that typing redraws it only when it has something new to say.
local shownDirty, shownProblem

---@return nil
function context.changed()
  failure = nil
  if view == AddonsView then return end
  if session.dirty() ~= shownDirty or session.problem() ~= shownProblem then rebuildHeader() end
end

---@param layout openmw.ui.Layout
---@return nil
function context.refocus(layout)
  if surface and surface.focused() then surface.focus(layout) end
end

-- What the playlists were when the window last took them in. A save here is announced like any other
-- change, and has nothing new to say.
---@type integer?
local shownRevision

---@return nil
local function rebuildAll()
  shownRevision = Catalog.revision()
  context.rebuildList()
  context.rebuild()
end

---@return boolean saved
local function save()
  local saved, problem = session.save()
  if saved then
    playlistList.reveal(session.id)
    rebuildAll()
  else
    failure = problem
    rebuildHeader()
  end
  return saved
end

---Do something that leaves the open playlist, once its unsaved changes are dealt with.
---@param action fun()
---@return nil
local function leaving(action)
  if not session.dirty() then
    action()
    return
  end

  Dialog.open {
    title = 'Unsaved changes',
    body = {
      StrFormat('"%s" has changes that are not saved.', playlistList.displayName(session.id)),
    },
    actions = {
      {
        name = 'save',
        label = 'Save',
        onActivate = function()
          if save() then action() end
        end,
      },
      {
        name = 'discard',
        label = 'Discard',
        tone = 'negative',
        onActivate = function()
          session.discard()
          action()
        end,
      },
      { name = 'cancel', label = 'Keep editing' },
    },
  }
end

---@param id string
---@return nil
local function openPlaylist(id)
  session.open(id)
  resetPages()
  playlistList.markSelected()
  context.rebuild()
end

---@param id string
---@return nil
function context.select(id)
  if id == session.id and not mode then return end
  leaving(function() openPlaylist(id) end)
end

---@param index integer
---@return nil
local function setView(index)
  if view == index then return end
  view, mode, exported, failure = index, nil, nil, nil
  rebuildAll()
end

---@param id string
---@return nil
function context.show(id)
  leaving(function()
    session.open(id)
    resetPages()
    playlistList.reveal(id)
    setView(1)
  end)
end

---@return nil
function context.startNew()
  leaving(function()
    resetPages()
    mode, newName, newCategory = 'new', '', 1
    context.rebuild()
  end)
end

---@return nil
local function confirmRevert()
  local deletes = session.revertDeletes()
  local name = playlistList.displayName(session.id)

  Dialog.open {
    title = deletes and 'Delete playlist' or 'Revert playlist',
    body = deletes and { StrFormat('Delete "%s"? This cannot be undone.', name) } or {
      StrFormat('Throw away every edit to "%s", saved or not,', name),
      'and go back to its playlist file? This cannot be undone.',
    },
    actions = {
      { name = 'cancel', label = 'Cancel' },
      {
        name = 'confirm',
        label = deletes and 'Delete' or 'Revert',
        tone = 'negative',
        onActivate = function()
          local problem = session.revert()
          if not problem then resetPages() end
          rebuildAll()
          failure = problem
          rebuildHeader()
        end,
      },
    },
  }
end

---@return nil
local function export()
  local lua, problem = session.export()
  if lua then
    mode, exported = 'export', lua
    context.rebuild()
  else
    failure = problem
    rebuildHeader()
  end
end

---@param id string
---@return S3maphorePlaylistSet?
local function playlistSet(id)
  local registry = MusicManager.playlistMetadata
  local setId = registry.getPlaylistSet(id)
  return setId and registry.getSet(setId)
end

---@param scope H3UI.Scope
---@param size openmw.util.Vector2
---@return openmw.ui.LayoutOrElement[]
local function buildList(scope, size)
  local listSize = UtilVector2(size.x, size.y - LineHeight - Gap)
  local children = {
    scope.tabs {
      name = 'views',
      items = ViewNames,
      selected = view,
      joined = true,
      props = { size = UtilVector2(size.x, LineHeight) },
      onSelect = setView,
    },
  }

  local rest = (view == AddonsView and addons.buildList or playlistList.build)(scope, listSize)
  for index = 1, #rest do
    children[index + 1] = rest[index]
  end
  return children
end

---@param scope H3UI.Scope
---@param size openmw.util.Vector2
---@return openmw.ui.LayoutOrElement[]
local function buildHeader(scope, size)
  if view == AddonsView then return addons.buildHeader(scope, size) end

  local working = session.working
  shownDirty, shownProblem = session.dirty(), session.problem()

  ---@param name string
  ---@param children openmw.ui.LayoutOrElement[]
  ---@return openmw.ui.Layout
  local function line(name, children)
    return Widgets.line(
      scope,
      { name = name, width = size.x, centered = true, children = children }
    )
  end

  ---@param text string
  ---@return openmw.ui.Layout
  local function titleLine(text)
    return line('title', { scope.text { role = 'title', text = text } })
  end

  if mode == 'new' then return { titleLine 'New playlist' } end
  if not session.id then return {} end

  local title = titleLine(playlistList.displayName(session.id))
  if not working then return { title } end

  local deletes = session.revertDeletes()
  local problem = failure or shownProblem
  local note = shownDirty and 'Not saved' or 'No unsaved changes'
  local set = not PlaylistSets.allows(session.id) and playlistSet(session.id) or nil

  return {
    title,
    line('actions', {
      Widgets.action(scope, {
        name = 'save',
        label = 'Save',
        enabled = shownDirty and not shownProblem,
        onActivate = save,
      }),
      Widgets.action(scope, {
        name = 'revert',
        label = deletes and 'Delete' or 'Revert',
        enabled = session.canRevert(),
        onActivate = confirmRevert,
      }),
      Widgets.action(scope, {
        name = 'export',
        label = 'Export',
        enabled = not shownProblem,
        onActivate = export,
      }),
      scope.toggle {
        name = 'active',
        label = 'Playlist',
        value = working.properties.active ~= false,
        ---@param value boolean
        ---@return nil
        onChange = function(value)
          working.properties.active = value
          context.changed()
          if mode == 'export' then export() end
        end,
      },
    }),
    -- On a line of its own, so the buttons stay where they are when it comes and goes.
    line('note', {
      scope.text {
        text = problem or note,
        tone = problem and 'negative' or not shownDirty and 'muted' or nil,
      },
      set and Widgets.action(scope, {
        name = 'addon',
        label = StrFormat('Off with %s', set.title),
        onActivate = function()
          addons.reveal(set.id)
          setView(AddonsView)
        end,
      }) or nil,
    }),
    line('pages', {
      scope.tabs {
        name = 'tabs',
        items = TabNames,
        selected = tab,
        buttonProps = {},
        props = { gap = Gap },
        ---@param index integer
        ---@return nil
        onSelect = function(index)
          tab, mode, exported = index, nil, nil
          session.clearInvalid()
          pane.body.rebuild()
          -- The tabs show by themselves which is open.
          if failure then rebuildHeader() end
          context.changed()
        end,
      },
    }),
  }
end

---@param scope H3UI.Scope
---@param size openmw.util.Vector2
---@return openmw.ui.LayoutOrElement[]
local function buildNew(scope, size)
  ---@return string
  local function trimmed() return StrMatch(newName, '^%s*(.-)%s*$') end

  local field, problem = Widgets.textField(scope, {
    name = 'playlistName',
    value = newName,
    width = NameFieldWidth,
    problem = failure,
    problemWidth = size.x,
    centered = true,
    ---@param text string
    ---@return string?
    onChange = function(text)
      newName, failure = text, nil
      return trimmed() ~= '' and session.idProblem(trimmed()) or nil
    end,
  })

  return {
    Widgets.caption(scope, 'Name', size.x),
    Widgets.line(
      scope,
      { name = 'nameLine', width = size.x, centered = true, children = { field } }
    ),
    problem,
    Widgets.caption(scope, 'Plays during', size.x),
    Widgets.line(scope, {
      name = 'categoryLine',
      width = size.x,
      centered = true,
      children = {
        Widgets.selector(scope, {
          name = 'category',
          items = { 'Exploration', 'Combat', 'Special events' },
          selected = newCategory,
          ---@param index integer
          ---@return nil
          onSelect = function(index) newCategory = index end,
        }),
      },
    }),
    Widgets.line(scope, {
      name = 'actions',
      width = size.x,
      centered = true,
      children = {
        Widgets.action(scope, {
          name = 'create',
          label = 'Create',
          onActivate = function()
            local reason = session.create(trimmed(), NewCategories[newCategory])
            if reason then
              failure = reason
              context.rebuild()
              return
            end
            resetPages()
            tab = 1
            rebuildAll()
          end,
        }),
        Widgets.action(scope, {
          name = 'cancel',
          label = 'Cancel',
          onActivate = function()
            mode, failure = nil, nil
            context.rebuild()
          end,
        }),
      },
    }),
  }
end

---@param scope H3UI.Scope
---@param size openmw.util.Vector2
---@return openmw.ui.LayoutOrElement[]
local function buildExport(scope, size)
  local boxHeight = size.y - LineHeight - Gap
  return {
    Widgets.line(scope, {
      name = 'export',
      width = size.x,
      centered = true,
      children = {
        Widgets.action(scope, {
          name = 'close',
          label = 'Close',
          onActivate = function()
            mode, exported = nil, nil
            context.rebuild()
          end,
        }),
        scope.text { text = 'Copy this into a .lua file in a Playlists folder.' },
      },
    }),
    scope.box {
      name = 'lua',
      props = { size = UtilVector2(size.x, boxHeight) },
      children = {
        scope.textInput {
          name = 'text',
          text = exported,
          props = {
            autoSize = false,
            multiline = true,
            size = UtilVector2(size.x - 8, boxHeight - 8),
            textAlignV = ui.ALIGNMENT.Start,
          },
        },
      },
    },
  }
end

---@param scope H3UI.Scope
---@param size openmw.util.Vector2
---@return openmw.ui.LayoutOrElement[]
local function buildBody(scope, size)
  if view == AddonsView then return addons.buildBody(scope, size) end
  if mode == 'new' then return buildNew(scope, size) end
  if mode == 'export' then return buildExport(scope, size) end

  if not session.id then
    return { Widgets.caption(scope, 'Pick a playlist, or make a new one.', size.x) }
  end
  if session.working then return pages[tab].build(scope, size) end

  local children = { Widgets.caption(scope, session.readOnly, size.x) }
  if session.canRevert() then
    children[2] = Widgets.line(scope, {
      name = 'readOnly',
      width = size.x,
      centered = true,
      children = {
        Widgets.action(scope, {
          name = 'revert',
          label = 'Delete saved edits',
          onActivate = confirmRevert,
        }),
      },
    })
  end
  return children
end

---@return openmw.util.Vector2
local function layerSize()
  local index = UiLayers.indexOf(Layer)
  local layer = index and UiLayers[index]
  return layer and layer.size or ui.screenSize()
end

---Fit the list, header and page to the window.
---@param scope H3UI.Scope
---@param size openmw.util.Vector2
---@return nil
local function buildPanes(scope, size)
  local previous = pane
  local width, height = size.x - ChromeWidth, size.y - ChromeHeight
  local listWidth = UtilClamp(MathFloor(width * 0.32), 220, 340)
  local pageWidth = width - listWidth - 2 * Gap - 1

  pane = {}
  pane.list = makePane(scope, 'list', UtilVector2(listWidth, height), buildList)
  pane.header = makePane(scope, 'header', UtilVector2(pageWidth, HeaderHeight), buildHeader)
  pane.body =
    makePane(scope, 'body', UtilVector2(pageWidth, height - HeaderHeight - 2 * Gap - 1), buildBody)

  scope.setChildren(panes, {
    pane.list.element,
    scope.divider { orientation = 'vertical', length = height },
    scope.column {
      name = 'editor',
      gap = Gap,
      children = {
        pane.header.element,
        scope.divider { orientation = 'horizontal', length = pageWidth },
        pane.body.element,
      },
    },
  })

  if previous.list then
    previous.list.destroy()
    previous.header.destroy()
    previous.body.destroy()
  end
end

---@return nil
local function unmount()
  Dialog.close()
  Tooltip.hide()
  if rootScope then rootScope.destroy() end
  if element then element:destroy() end
  element, rootScope, surface, pane = nil, nil, nil, {}
end

---Leave whatever is open inside the window.
---@return boolean left Whether there was anything to leave.
local function stepBack()
  if Dialog.isOpen() then
    Dialog.close()
    return true
  end
  if mode then
    mode, exported, failure = nil, nil, nil
    context.rebuild()
    return true
  end
  return view ~= AddonsView and session.working ~= nil and pages[tab].cancel()
end

---@return nil
local function cancel()
  if not stepBack() then PlaylistEditor.hide() end
end

---@return nil
local function mount()
  local available = layerSize()
  local smallest =
    UtilVector2(MathMin(SmallestSize.x, available.x), MathMin(SmallestSize.y, available.y))
  local size = windowSize
    or UtilVector2(
      MathMin(MathFloor(available.x * 0.8), LargestSize.x),
      MathMin(MathFloor(available.y * 0.8), LargestSize.y)
    )
  windowSize = UtilVector2(
    UtilClamp(size.x, smallest.x, available.x),
    UtilClamp(size.y, smallest.y, available.y)
  )
  local position = windowPosition
    or UtilVector2((available.x - windowSize.x) / 2, (available.y - windowSize.y) / 2)
  windowPosition = UtilVector2(
    MathFloor(MathMax(0, MathMin(position.x, available.x - windowSize.x))),
    MathFloor(MathMax(0, MathMin(position.y, available.y - windowSize.y)))
  )

  local base = Interfaces.H3UI.scope { element = function() return element end }
  local scope = base.child { element = function() return element end }
  rootScope = base

  panes = scope.row { name = 'panes', gap = Gap, children = {} }

  local resized = false
  ---@return nil
  local function finishResize()
    if not resized then return end
    resized = false
    session.clearInvalid()
    buildPanes(scope, windowSize --[[@as openmw.util.Vector2]])
  end

  local window = scope.window {
    name = 'S3maphore_PlaylistEditor',
    title = 'S3maphore Playlists',
    position = windowPosition,
    size = windowSize,
    minSize = smallest,
    closable = true,
    ---@return nil
    onClose = function() PlaylistEditor.hide() end,
    ---@param moved openmw.util.Vector2
    ---@return nil
    onMove = function(moved)
      windowPosition = moved
      scope.invalidate()
    end,
    ---@param newSize openmw.util.Vector2
    ---@param moved openmw.util.Vector2
    ---@return nil
    onResize = function(newSize, moved)
      windowSize, windowPosition, resized = newSize, moved, true
      scope.invalidate()
    end,
    events = {
      mouseRelease = require('openmw.async'):callback(finishResize),
      focusLoss = require('openmw.async'):callback(finishResize),
    },
    children = { panes },
  }
  window.layer = Layer

  buildPanes(scope, windowSize)
  element = ui.create(window)
  surface = base.surface { onCancel = cancel }
end

---@return nil
function PlaylistEditor.init() ready = true end

---@return boolean
function PlaylistEditor.isVisible() return element ~= nil end

---Take in a change to the playlists. Unsaved work stays as it is.
---@return nil
function PlaylistEditor.refresh()
  if not element or shownRevision == Catalog.revision() then return end

  shownRevision = Catalog.revision()
  context.rebuildList()
  if view == AddonsView or not session.dirty() and not mode then
    session.refresh()
    context.rebuild()
  end
end

---@return nil
local function enterMode() Interfaces.UI.setMode(Interfaces.UI.MODE.Interface, { windows = {} }) end

---@return nil
function PlaylistEditor.show()
  if not ready or element then return end

  core.sendGlobalEvent 'S3maphorePlaylistEditorOpened'
  enterMode()

  shownRevision = Catalog.revision()
  session.refresh()
  if not session.id then
    local first = playlistList.first()
    if first then session.open(first) end
  end
  mount()
end

---@return nil
local function close()
  if not element then return end

  unmount()
  mode, exported, failure = nil, nil, nil
  core.sendGlobalEvent 'S3maphorePlaylistEditorClosed'
  Interfaces.UI.removeMode(Interfaces.UI.MODE.Interface)
end

---@return nil
function PlaylistEditor.hide()
  if element then leaving(close) end
end

---@return nil
function PlaylistEditor.toggle()
  if element then
    PlaylistEditor.hide()
  else
    PlaylistEditor.show()
  end
end

---The game leaves interface mode by itself on Escape and on a controller's B, and scripts hear of
---it only afterwards. Both mean Cancel here: they leave what is open inside the window first, and
---unsaved work brings the window back with the question of what to do about it.
---@param newMode? string
---@return nil
function PlaylistEditor.onInterfaceLeft(newMode)
  if not element then return end

  if not newMode and stepBack() then
    enterMode()
  elseif not session.dirty() then
    close()
  elseif not newMode then
    enterMode()
    PlaylistEditor.hide()
  end
end

---@return nil
function PlaylistEditor.onViewportResized()
  if not element then return end

  session.clearInvalid()
  unmount()
  mount()
end

return PlaylistEditor
