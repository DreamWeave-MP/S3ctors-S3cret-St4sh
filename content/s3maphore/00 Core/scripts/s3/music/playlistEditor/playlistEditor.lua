---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlist editor window: a list of playlists beside the one being edited. The list, the header
---and the page each redraw on their own.

local Interfaces = require 'openmw.interfaces'
local core = require 'openmw.core'
local input = require 'openmw.input'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local Dialog = require 'scripts.s3.music.playlistEditor.dialog'
local MusicManager = require 'scripts.s3.music.musicManager'
local MusicSettings = require 'scripts.s3.music.musicSettings'
local Player = require 'scripts.s3.music.player'
local PlaylistSets = require 'scripts.s3.music.playlistSets'
local RightNow = require 'scripts.s3.music.playlistEditor.rightNow'
local Status = require 'scripts.s3.music.playlistEditor.status'
local Text = require 'scripts.s3.music.text'
local Tooltip = require 'scripts.s3.music.playlistEditor.tooltip'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'
local makeAbout = require 'scripts.s3.music.playlistEditor.about'
local makeAddons = require 'scripts.s3.music.playlistEditor.addons'
local makeConditions = require 'scripts.s3.music.playlistEditor.conditions'
local makeHere = require 'scripts.s3.music.playlistEditor.here'
local makeNewPlaylist = require 'scripts.s3.music.playlistEditor.newPlaylist'
local makePastePlaylist = require 'scripts.s3.music.playlistEditor.pastePlaylist'
local makePlayerStrip = require 'scripts.s3.music.playlistEditor.playerStrip'
local makePlaylistList = require 'scripts.s3.music.playlistEditor.playlistList'
local makeProperties = require 'scripts.s3.music.playlistEditor.properties'
local makeSession = require 'scripts.s3.music.playlistEditor.session'
local makeSettings = require 'scripts.s3.music.playlistEditor.settings'
local makeTracks = require 'scripts.s3.music.playlistEditor.tracks'

local MathFloor, MathMax, MathMin, StrFormat, TableConcat =
  math.floor, math.max, math.min, string.format, table.concat

local UiLayers, UtilClamp, UtilVector2 = ui.layers, util.clamp, util.vector2

local Layer = 'Windows'
local Gap, LineHeight = Widgets.Gap, Widgets.LineHeight

-- What the window's frame, caption and padding take from its size.
local ChromeWidth, ChromeHeight = 32, 52
local LargestSize, SmallestSize = UtilVector2(1100, 820), UtilVector2(760, 480)
-- What the open playlist does now takes one line, and why this many.
local ReasonLines = 2
-- The title, that line, the buttons and the tabs.
local HeaderHeight = 4 * LineHeight + 4 * Gap
-- What a button is wider than its label.
local ButtonPadding = 24
local SmallestBody = 4 * LineHeight
-- How many lines of music files the Share page shows before they have to be scrolled.
local LongestMusicList = 8

local SongsTab = 2
-- By what the open playlist does.
local StateTones = {
  Idle = 'muted',
  Listening = 'positive',
  Never = 'negative',
  Playing = 'positive',
  Waiting = 'positive',
}
local ViewNames = { Text 'ViewPlaylists', Text 'ViewHere', Text 'ViewAddons', Text 'ViewSettings' }
local PlaylistsView, HereView, AddonsView, SettingsView = 1, 2, 3, 4

local PlaylistEditor = {}

local session = makeSession(Catalog, MusicManager.playlistMetadata)

local ready = false

---@type openmw.ui.Element?
local element
---@type H3UI.Scope?
local rootScope
---@type H3UI.Surface?
local surface
---@type openmw.ui.Layout
local panes
---@type table<'body'|'header'|'list'|'player', S3maphorePlaylistEditorPane>
local pane = {}

-- Where the player left the window, for the next time it opens.
---@type openmw.util.Vector2?
local windowPosition
---@type openmw.util.Vector2?
local windowSize

local tab, view = 1, 1
---@type 'new'|'paste'|'export'?
local mode
---@type string?
local exported
-- Whether to share a playlist as the text of a book in a plugin.
local asSongbook = false
---@type string?
local failure
-- Whether to say that the game has to be saved too.
local justSaved = false

---@type S3maphorePlaylistEditorContext
local context = {
  session = session,
  changed = function() end,
  leavePage = function() end,
  leaving = function() end,
  rebuild = function() end,
  rebuildHeader = function() end,
  rebuildList = function() end,
  refocus = function() end,
  browse = function() end,
  select = function() end,
  show = function() end,
  startNew = function() end,
  startPaste = function() end,
}

local addons = makeAddons(context)
local here = makeHere(context)
local settings = makeSettings(context)
-- What stands in the place of the playlists and the open one.
---@type table<integer, S3maphorePlaylistEditorAddons|S3maphorePlaylistEditorHere|S3maphorePlaylistEditorSettings>
local otherViews = { [HereView] = here, [AddonsView] = addons, [SettingsView] = settings }
local playlistList = makePlaylistList(context)
local strip = makePlayerStrip(context)
---@type S3maphorePlaylistEditorPage[]
local pages = {
  makeConditions(context),
  makeTracks(context),
  makeProperties(context),
  makeAbout(context),
}
---@type S3maphorePlaylistEditorNewPage, S3maphorePlaylistEditorNewPage
local newPage, pastePage

---@return nil
local function resetPages()
  for index = 1, #pages do
    pages[index].reset()
  end
  settings.reset()
  mode, exported, failure, justSaved = nil, nil, nil, false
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

context.rebuildHeader = rebuildHeader

---@return nil
function context.rebuildList()
  if pane.list then pane.list.rebuild() end
end

---Go back from the page that covers the playlist's own.
---@return nil
function context.leavePage()
  mode, exported, failure = nil, nil, nil
  context.rebuild()
end

---@param id string
---@return S3maphorePlaylistSet?
local function playlistSet(id)
  local registry = MusicManager.playlistMetadata
  local setId = registry.getPlaylistSet(id)
  return setId and registry.getSet(setId)
end

---The set that keeps the open playlist from playing, by being switched off.
---@return S3maphorePlaylistSet?
local function setInTheWay()
  return not PlaylistSets.allows(session.id) and playlistSet(session.id) or nil
end

---What the open playlist does at this moment.
---@return string state
---@return string? reason
local function describeStatus()
  return RightNow.describe(session, Status.whyNever(session, setInTheWay()))
end

---@return nil
function context.rebuild()
  session.clearInvalid()
  if pane.body then pane.body.rebuild() end
  rebuildHeader()
end

---The song that waits for the player to pick a playlist to copy it to.
---@return string? path
---@return string? name
local function songToCopy()
  if mode or view ~= PlaylistsView or tab ~= SongsTab then return end
  return pages[SongsTab].copying()
end

-- What the header last showed, so that typing redraws it only when it has something new to say.
local shownCount, shownDirty, shownProblem, shownReason, shownState

---Whether the header no longer says how things are.
---@return boolean
local function headerIsOld()
  if session.dirty() ~= shownDirty or session.problem() ~= shownProblem then return true end
  if not session.working then return false end
  local state, reason = describeStatus()
  return state ~= shownState
    or reason ~= shownReason
    or #session.working.properties.tracks ~= shownCount
end

---@return nil
function context.changed()
  failure, justSaved = nil, false
  if view == PlaylistsView and headerIsOld() then rebuildHeader() end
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

---@param saved? fun() What to do next, once there is nothing left to save.
---@return nil
local function save(saved)
  ---@return nil
  local function store()
    local ok, problem = session.save()
    if not ok then
      failure = problem
      rebuildHeader()
      return
    end
    playlistList.reveal(session.id)
    justSaved = true
    rebuildAll()
    if saved then saved() end
  end

  if session.problem() or not Status.newlyEverywhere(session) then
    store()
    return
  end

  Dialog.open {
    title = Text 'EverywhereTitle',
    body = {
      Text('EverywhereBody', { playlist = playlistList.displayName(session.id) }),
      Text 'EverywhereAdvice',
    },
    actions = {
      { name = 'cancel', label = Text 'KeepEditing' },
      { name = 'save', label = Text 'SaveAnyway', onActivate = store },
    },
  }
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
    title = Text 'UnsavedTitle',
    body = { Text('UnsavedBody', { playlist = playlistList.displayName(session.id) }) },
    actions = {
      {
        name = 'save',
        label = Text 'Save',
        onActivate = function() save(action) end,
      },
      {
        name = 'discard',
        label = Text 'Discard',
        tone = 'negative',
        onActivate = function()
          session.discard()
          action()
        end,
      },
      { name = 'cancel', label = Text 'KeepEditing' },
    },
  }
end

context.leaving = leaving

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
  local song, name = songToCopy()
  if song then
    local problem = session.copySong(song, id)
    if not problem then
      pages[SongsTab].stopCopying()
      rebuildAll()
    end
    ui.showMessage(
      problem or Text('SongCopiedTo', { playlist = playlistList.displayName(id), song = name })
    )
    return
  end
  if id == session.id and not mode then return end
  leaving(function() openPlaylist(id) end)
end

---@param id? string
---@return nil
function context.browse(id)
  if id and mode ~= 'new' and mode ~= 'paste' and not songToCopy() and not session.dirty() then
    openPlaylist(id)
  end
  context.rebuildList()
end

---@param index integer
---@return nil
local function setView(index)
  if view == index then return end
  view, mode, exported, failure = index, nil, nil, nil
  settings.reset()
  here.reset()
  rebuildAll()
end

---@param id string
---@return nil
function context.show(id)
  ---@return nil
  local function open()
    if id ~= session.id then session.open(id) end
    resetPages()
    playlistList.reveal(id)
    view, tab = PlaylistsView, 1
    rebuildAll()
  end
  if id == session.id and not mode then
    open()
  else
    leaving(open)
  end
end

---@return nil
function context.startNew()
  leaving(function()
    resetPages()
    newPage.reset()
    mode = 'new'
    context.rebuild()
  end)
end

---@return nil
function context.startPaste()
  pastePage.reset()
  mode = 'paste'
  context.rebuild()
end

---@return nil
local function confirmRevert()
  local deletes = session.revertDeletes()
  local name = playlistList.displayName(session.id)

  Dialog.open {
    title = Text(deletes and 'DeleteTitle' or 'UndoTitle'),
    body = deletes and { Text('DeleteBody', { playlist = name }) }
      or { Text('UndoBody', { playlist = name }), Text 'UndoWarning' },
    actions = {
      { name = 'cancel', label = Text 'Cancel' },
      {
        name = 'confirm',
        label = Text(deletes and 'Delete' or 'UndoAll'),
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

---Show the open playlist as text. What it was shown as stays when it cannot be.
---@param isSongbook boolean
---@return nil
local function export(isSongbook)
  local text, problem = session.export(isSongbook)
  if text then
    mode, exported, asSongbook, failure = 'export', text, isSongbook, nil
    context.rebuild()
  else
    failure = problem
    rebuildHeader()
  end
end

newPage = makeNewPlaylist(context, function()
  resetPages()
  tab = SongsTab
  pages[SongsTab].start()
  rebuildAll()
end)

pastePage = makePastePlaylist(context, function()
  resetPages()
  playlistList.reveal(session.id)
  tab = SongsTab
  rebuildAll()
end)

---@param scope H3UI.Scope
---@param size openmw.util.Vector2
---@return openmw.ui.LayoutOrElement[]
local function buildList(scope, size)
  local listSize = UtilVector2(size.x, size.y - LineHeight - Gap)
  ---@type openmw.ui.LayoutOrElement[]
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

  local other = otherViews[view]
  local rest = (other and other.buildList or playlistList.build)(scope, listSize)
  for index = 1, #rest do
    children[index + 1] = rest[index]
  end
  return children
end

---Listen to the open playlist, or stop if that is what plays.
---@return nil
local function listenToOpen()
  if not session.working then return end
  local listening = Player.listening()
  if listening and listening.playlistId == session.id then
    Player.stop()
  else
    Player.listen(session.working.properties.tracks, 1, session.id)
  end
end

---Use and Remove are for the song that is picked on the Songs page. Anywhere else, Use is for the
---playlist itself.
---@param intent 'use'|'remove'
---@return boolean handled
local function onIntent(intent)
  if view ~= PlaylistsView or mode or not session.working then return false end
  local page = pages[tab]
  if page.intent and page.intent(intent) then return true end
  if intent == 'remove' or page.intent then return false end
  listenToOpen()
  return true
end

---@param scope H3UI.Scope
---@param size openmw.util.Vector2
---@return openmw.ui.LayoutOrElement[]
local function buildHeader(scope, size)
  local other = otherViews[view]
  if other then return other.buildHeader(scope, size) end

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

  if mode == 'new' then return { titleLine(Text 'NewPlaylist') } end
  if mode == 'paste' then return { titleLine(Text 'PasteTitle') } end
  if not session.id then return {} end

  local title = titleLine(playlistList.displayName(session.id))
  if not working then return { title } end

  local deletes = session.revertDeletes()
  local problem = failure or shownProblem
  local set = playlistSet(session.id)
  local tracks = working.properties.tracks
  shownCount, shownState, shownReason = #tracks, describeStatus()
  local listening = Player.listening()
  local isListening = listening ~= nil and listening.playlistId == session.id

  local reason = problem or justSaved and Text 'NoteSaved' or shownReason or ''
  local revertLabel = Text(deletes and 'Delete' or 'UndoAll')

  local tabNames = {
    Text 'TabWhen',
    Text('TabWithCount', { count = #tracks, tab = Text 'TabSongs' }),
    Text 'TabOptions',
    Text 'TabAbout',
  }

  -- The link to the add-on is with the buttons where there is room, and beside the tabs otherwise.
  local setLabel = set and Text('OpenSet', { set = set.title }) or ''
  local labels = TableConcat {
    Text 'Save',
    revertLabel,
    Text 'Share',
    Text 'Listen',
    Text 'Disabled',
    setLabel,
  }
  local hasRoom = Widgets.fits(scope, labels, size.x - 6 * ButtonPadding - 5 * Gap)
  local setLink = set
      and Widgets.action(scope, {
        name = 'addon',
        label = hasRoom and setLabel or Text 'OpenSetShort',
        onActivate = function()
          addons.reveal(set.id)
          setView(AddonsView)
        end,
      })
    or nil

  return {
    title,
    line('state', {
      scope.text {
        text = Text(StrFormat('State_%s', shownState)),
        tone = StateTones[shownState],
      },
    }),
    scope.text {
      name = 'reason',
      text = reason,
      tone = problem and 'negative' or 'muted',
      props = {
        autoSize = false,
        multiline = true,
        size = UtilVector2(size.x, ReasonLines * Widgets.textSize(scope)),
        textAlignH = ui.ALIGNMENT.Center,
        wordWrap = true,
      },
    },
    line('actions', {
      Widgets.action(scope, {
        name = 'save',
        label = Text 'Save',
        enabled = shownDirty and not shownProblem,
        onActivate = function() save() end,
      }),
      Widgets.action(scope, {
        name = 'revert',
        label = revertLabel,
        enabled = session.canRevert(),
        onActivate = confirmRevert,
      }),
      Widgets.action(scope, {
        name = 'share',
        label = Text 'Share',
        enabled = not shownProblem,
        onActivate = function() export(false) end,
      }),
      Widgets.listen(scope, {
        listening = isListening,
        enabled = MusicSettings.MusicEnabled and #tracks > 0,
        onActivate = listenToOpen,
      }),
      scope.toggle {
        name = 'active',
        onLabel = Text 'Enabled',
        offLabel = Text 'Disabled',
        labelProps = Widgets.widestLabel(scope, { Text 'Enabled', Text 'Disabled' }),
        value = working.properties.active ~= false,
        ---@param value boolean
        ---@return nil
        onChange = function(value)
          working.properties.active = value
          context.changed()
          if mode == 'export' then export(asSongbook) end
        end,
      },
      hasRoom and setLink or nil,
    }),
    line('pages', {
      scope.tabs {
        name = 'tabs',
        items = tabNames,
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
      not hasRoom and setLink or nil,
    }),
  }
end

---@param scope H3UI.Scope
---@param size openmw.util.Vector2
---@return openmw.ui.LayoutOrElement[]
local function buildExport(scope, size)
  local tracks = session.working.properties.tracks
  local textSize = Widgets.textSize(scope)
  local listHeight = MathMin(#tracks, LongestMusicList) * textSize + 2 * Gap
  local room = size.y - 2 * LineHeight - 3 * Gap - listHeight

  ---@param name string
  ---@param text string
  ---@param height number
  ---@return openmw.ui.Element
  local function copyBox(name, text, height)
    return Widgets.copyText(scope, {
      name = name,
      text = text,
      size = UtilVector2(size.x, height),
      multiline = true,
    })
  end

  return {
    Widgets.line(scope, {
      name = 'share',
      width = size.x,
      centered = true,
      children = {
        Widgets.action(scope, {
          name = 'close',
          label = Text 'Close',
          onActivate = context.leavePage,
        }),
        Widgets.action(scope, {
          name = 'songbook',
          label = asSongbook and Text 'ShareAsText' or Text 'ShareAsSongbook',
          onActivate = function() export(not asSongbook) end,
        }),
        scope.text { text = asSongbook and Text 'ShareSongbookHowTo' or Text 'ShareHowTo' },
      },
    }),
    copyBox('lua', exported or '', room),
    Widgets.caption(scope, Text('ShareMusic', { count = #tracks }), size.x),
    copyBox('music', TableConcat(tracks, '\n'), listHeight),
  }
end

---@param scope H3UI.Scope
---@param size openmw.util.Vector2
---@return openmw.ui.LayoutOrElement[]
local function buildBody(scope, size)
  local other = otherViews[view]
  if other then return other.buildBody(scope, size) end
  if mode == 'new' then return newPage.build(scope, size) end
  if mode == 'paste' then return pastePage.build(scope, size) end
  if mode == 'export' then return buildExport(scope, size) end

  if not session.id then return { Widgets.caption(scope, Text 'PickPlaylist', size.x) } end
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
          label = Text 'DeleteEdits',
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
  local width = size.x - ChromeWidth
  local height = size.y - ChromeHeight - strip.Height - Gap
  local headerHeight = HeaderHeight + ReasonLines * Widgets.textSize(scope)
  -- On a screen too small for it all, the page goes over the edge.
  local bodyHeight = MathMax(height - headerHeight - 2 * Gap - 1, SmallestBody)
  local listWidth = UtilClamp(MathFloor(width * 0.335), 220, 340)
  local pageWidth = width - listWidth - 2 * Gap - 1

  pane = {}
  pane.player = makePane(
    scope,
    'bottom',
    UtilVector2(width, strip.Height),
    function(paneScope, paneSize) return { strip.build(paneScope, paneSize) } end
  )
  pane.list = makePane(scope, 'list', UtilVector2(listWidth, height), buildList)
  pane.header = makePane(scope, 'header', UtilVector2(pageWidth, headerHeight), buildHeader)
  pane.body = makePane(scope, 'body', UtilVector2(pageWidth, bodyHeight), buildBody)

  scope.setChildren(panes, {
    scope.row {
      name = 'halves',
      gap = Gap,
      children = {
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
      },
    },
    pane.player.element,
  })

  if previous.list then
    previous.player.destroy()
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
  strip.close()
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
  if view == SettingsView then return settings.cancel() end
  return view == PlaylistsView and session.working ~= nil and pages[tab].cancel()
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

  panes = scope.column { name = 'panes', gap = Gap, children = {} }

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
    title = Text 'WindowTitle',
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
  surface = base.surface {
    onCancel = cancel,
    onIntent = onIntent,
    ---@param layout? openmw.ui.Layout
    ---@return nil
    onFocus = function(layout)
      if view == SettingsView then settings.onFocus(layout) end
    end,
    ---@param device H3UI.InputBindingDevice
    ---@param button integer
    ---@return boolean
    onPress = function(device, button)
      return view == SettingsView and settings.onPress(device, button)
    end,
  }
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
    -- The settings do not show the playlists, and a field may be in use there.
    if view ~= SettingsView then context.rebuild() end
  end
end

---Whether the next key or button is the player's pick for one of S3maphore's own.
---@return boolean
function PlaylistEditor.isPickingKey() return view == SettingsView and settings.isPickingKey() end

---Follow the music. Called every frame.
---@return nil
function PlaylistEditor.update()
  if not element then return end
  if view == SettingsView then settings.follow() end
  if not strip.update() then return end
  for index = 1, #pages do
    if pages[index].follow then pages[index].follow() end
  end
  if view == PlaylistsView or view == HereView then rebuildHeader() end
end

---The buttons of a controller that work a music player.
---@param button integer
---@return nil
function PlaylistEditor.onControllerButton(button)
  if not element or Dialog.isOpen() or PlaylistEditor.isPickingKey() then return end
  if button == input.CONTROLLER_BUTTON.LeftShoulder then
    Player.previous()
  elseif button == input.CONTROLLER_BUTTON.RightShoulder then
    MusicManager.requestSkip()
  end
end

---@return nil
local function enterMode() Interfaces.UI.setMode(Interfaces.UI.MODE.Interface, { windows = {} }) end

---@return nil
function PlaylistEditor.show()
  if not ready or element then return end

  core.sendGlobalEvent 'S3maphorePlaylistEditorOpened'
  here.reset()
  enterMode()

  shownRevision = Catalog.revision()
  session.refresh()
  if not session.id then
    local _, playing = Player.current()
    local first = playing and Catalog.section(playing) and playing or playlistList.first()
    if first then
      session.open(first)
      playlistList.reveal(first)
    end
  end
  mount()
end

---@return nil
local function close()
  if not element then return end

  unmount()
  Player.stop()
  pages[SongsTab].stopCopying()
  settings.reset()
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
