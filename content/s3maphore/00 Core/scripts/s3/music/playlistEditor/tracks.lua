---@module 'doc.s3maphoreTypes'
---@omw-context player

---The "Songs" tab: the playlist's files in order, and a browser for the installed music.

local util = require 'openmw.util'
local vfs = require 'openmw.vfs'

local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local StrFormat, StrLower, StrSub, TableInsert, TableRemove, TableSort =
  string.format, string.lower, string.sub, table.insert, table.remove, table.sort

local UtilVector2 = util.vector2

local MusicFolder = 'music/'
local IsTrack = require('scripts.s3.music.util').isTrack

local ButtonsWidth = 222
local ClearWidth, RowHeight, SearchHeight = 28, 20, 24

---@type string[]?
local musicFiles

---@return string[]
local function installedMusic()
  if musicFiles then return musicFiles end

  musicFiles = {}
  for path in vfs.pathsWithPrefix(MusicFolder) do
    if IsTrack(path) then musicFiles[#musicFiles + 1] = path end
  end
  TableSort(musicFiles)
  return musicFiles
end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorPage
return function(context)
  local session = context.session

  local browsing = false
  -- The buttons of the tracks that are built, for focus to follow a track that moves.
  local moveButtons = {}
  -- The list of files on screen. Its own callbacks must not hold it: that would keep every list
  -- ever built.
  ---@type H3.CollectionScroller?
  local fileRows
  local browserOffset, offset, query = 0, 0, ''

  local page = {}

  ---@return nil
  function page.reset()
    browsing, browserOffset, offset, query = false, 0, 0, ''
  end

  ---@param open boolean
  ---@return nil
  local function browse(open)
    browsing, browserOffset, query = open, 0, ''
    context.rebuild()
  end

  ---Open the browser, for a playlist that has nothing to play yet.
  ---@return nil
  function page.start() browsing = true end

  ---@return boolean
  function page.cancel()
    if not browsing then return false end
    browse(false)
    return true
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  local function buildBrowser(ui, size)
    local tracks = session.working.properties.tracks
    local files = installedMusic()

    local used, items = {}, {}
    ---@return nil
    local function findUsed()
      used = {}
      for index = 1, #tracks do
        used[StrLower(tracks[index])] = index
      end
    end

    findUsed()
    for index = 1, #files do
      items[index] = {
        name = files[index],
        label = StrSub(files[index], #MusicFolder + 1),
        secondary = used[StrLower(files[index])] and Text 'Added' or '',
      }
    end

    local listHeight = size.y - Widgets.LineHeight - SearchHeight - 2 * Widgets.Gap

    local results = ui.searchableList {
      name = 'files',
      gap = Widgets.Gap,
      items = items,
      query = query,
      scroll = true,
      windowed = true,
      itemHeight = RowHeight,
      offset = browserOffset,
      inputProps = { size = UtilVector2(size.x - ClearWidth, SearchHeight) },
      listProps = { gap = Widgets.ListGap, size = UtilVector2(size.x, listHeight) },
      ---@param value string
      ---@return nil
      onQueryChange = function(value) query = value end,
      ---@param value number
      ---@return nil
      onScroll = function(value) browserOffset = value end,
      ---@param _ H3UI.ListItemOptions
      ---@param index integer
      ---@return boolean
      onActivate = function(_, index)
        local at = used[StrLower(files[index])]
        if at then
          TableRemove(tracks, at)
        else
          TableInsert(tracks, files[index])
        end
        findUsed()
        items[index].secondary = at and '' or Text 'Added'
        if fileRows then fileRows.refresh() end
        context.changed()
        return true
      end,
    }
    fileRows = ui.scroller(results)

    return {
      Widgets.line(ui, {
        name = 'browser',
        width = size.x,
        centered = true,
        children = {
          Widgets.action(ui, {
            name = 'done',
            label = Text 'Done',
            onActivate = function() browse(false) end,
          }),
          ui.text {
            text = Text(#files == 0 and 'NoMusicInstalled' or 'PromptChooseMusic'),
          },
        },
      }),
      results,
    }
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  local function buildTracks(ui, size)
    local tracks = session.working.properties.tracks
    local width = size.x - Widgets.ScrollBarSpace

    ---@type table<integer, S3maphorePlaylistEditorTrackRow>
    local rows = {}
    ---@type fun(index: integer)
    local refill

    ---@param index integer
    ---@param by integer
    ---@return nil
    local function move(index, by)
      local at = index + by
      tracks[index], tracks[at] = tracks[at], tracks[index]
      context.changed()
      refill(index)
      refill(at)
      -- Keyboard focus goes with the track, so the same button can be pressed again.
      local buttons = moveButtons[at]
      if buttons then
        local up = by < 0 and at > 1 or at == #tracks
        context.refocus(up and buttons.up or buttons.down)
      end
    end

    ---@param scope H3UI.Scope
    ---@param index integer
    ---@return openmw.ui.LayoutOrElement[]
    local function trackChildren(scope, index)
      local path = tracks[index]
      local missing = not vfs.fileExists(path)
      local label = StrFormat('%d. %s', index, path)
      if missing then label = Text('TrackMissing', { track = label }) end
      local up = Widgets.action(scope, {
        name = 'up',
        label = Text 'MoveUp',
        enabled = index > 1,
        onActivate = function() move(index, -1) end,
      })
      local down = Widgets.action(scope, {
        name = 'down',
        label = Text 'MoveDown',
        enabled = index < #tracks,
        onActivate = function() move(index, 1) end,
      })
      moveButtons[index] = { up = up, down = down }

      return {
        Widgets.clipped(scope, label, width - ButtonsWidth, missing and 'negative' or nil),
        up,
        down,
        Widgets.action(scope, {
          name = 'remove',
          label = Text 'Remove',
          onActivate = function()
            TableRemove(tracks, index)
            context.changed()
            context.rebuild()
          end,
        }),
      }
    end

    function refill(index)
      local row = rows[index]
      if row then row.scope.setChildren(row.layout, trackChildren(row.scope, index)) end
    end

    ---A row has an Element of its own, so the pointer on one of its buttons redraws that row alone,
    ---and a scroll moves the rows without redrawing them.
    ---@param index integer
    ---@return openmw.ui.Element
    local function renderTrack(index)
      local row = rows[index]
      if row then return row.element end

      local layout
      local rowElement, rowScope = ui.isolate(
        ---@param scope H3UI.Scope
        ---@return openmw.ui.Layout
        function(scope)
          layout = Widgets.line(scope, {
            name = StrFormat('track_%d', index),
            width = width,
            children = trackChildren(scope, index),
          })
          return layout
        end
      )
      rows[index] = { element = rowElement, layout = layout, scope = rowScope }
      return rowElement
    end

    moveButtons = {}

    local trackList = ui.isolate(
      ---@param scope H3UI.Scope
      ---@return openmw.ui.Layout
      function(scope)
        return scope.list {
          name = 'tracks',
          scroll = true,
          itemHeight = Widgets.LineHeight,
          itemCount = #tracks,
          renderItem = renderTrack,
          offset = offset,
          ---@param value number
          ---@return nil
          onScroll = function(value) offset = value end,
          props = {
            gap = Widgets.ListGap,
            size = UtilVector2(size.x, size.y - Widgets.LineHeight - Widgets.Gap),
          },
        }
      end
    )

    return {
      Widgets.line(ui, {
        name = 'summary',
        width = size.x,
        centered = true,
        children = {
          Widgets.action(ui, {
            name = 'addTracks',
            label = Text 'AddSongs',
            onActivate = function() browse(true) end,
          }),
          ui.text { text = Text(#tracks == 0 and 'NoSongsYet' or 'SongCount', { count = #tracks }) },
        },
      }),
      trackList,
    }
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function page.build(ui, size)
    if browsing then return buildBrowser(ui, size) end
    return buildTracks(ui, size)
  end

  return page
end
