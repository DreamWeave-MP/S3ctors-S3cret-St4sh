---@module 'doc.s3maphoreTypes'
---@omw-context player

---The "Songs" tab: the playlist's files in order, and a browser for the installed music.

local util = require 'openmw.util'
local vfs = require 'openmw.vfs'

local MusicSettings = require 'scripts.s3.music.musicSettings'
local Player = require 'scripts.s3.music.player'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local StrFormat, StrLower, StrSub, TableInsert, TableRemove, TableSort =
  string.format, string.lower, string.sub, table.insert, table.remove, table.sort

local UtilVector2 = util.vector2

local MusicFolder = 'music/'
local IsTrack = require('scripts.s3.music.util').isTrack

local ButtonsWidth = 300
-- What picking a song in the browser does.
local PickModes = { Text 'PickAdds', Text 'PickPlays' }
local ListenMode = 2
local ClearWidth, PickWidth, RowHeight, SearchHeight = 28, 130, 20, 24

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

  local browsing, pickMode = false, 1
  -- Marks the song that plays in the list on screen. Replaced with every list.
  ---@type fun()?
  local markPlaying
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
    browsing, browserOffset, offset, query, pickMode = false, 0, 0, '', 1
  end

  ---Show which song plays now.
  ---@return nil
  function page.follow()
    if markPlaying then markPlaying() end
  end

  ---@param open boolean
  ---@return nil
  local function browse(open)
    browsing, browserOffset, query, pickMode = open, 0, '', 1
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

    ---What is said beside a file.
    ---@param index integer
    ---@return string
    local function mark(index)
      if pickMode == ListenMode and files[index] == Player.current() then
        return Text 'SongPlaying'
      end
      return used[StrLower(files[index])] and Text 'Added' or ''
    end

    findUsed()
    for index = 1, #files do
      items[index] = {
        name = files[index],
        label = StrSub(files[index], #MusicFolder + 1),
        secondary = mark(index),
      }
    end

    function markPlaying()
      for index = 1, #files do
        items[index].secondary = mark(index)
      end
      if fileRows then fileRows.refresh() end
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
        if pickMode == ListenMode then
          Player.listen(files, index)
          return true
        end

        local at = used[StrLower(files[index])]
        if at then
          TableRemove(tracks, at)
        else
          TableInsert(tracks, files[index])
        end
        findUsed()
        items[index].secondary = mark(index)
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
          ui.tabs {
            name = 'pick',
            items = PickModes,
            selected = pickMode,
            joined = true,
            props = { size = UtilVector2(PickWidth, Widgets.LineHeight) },
            ---@param index integer
            ---@return nil
            onSelect = function(index)
              pickMode = index
              context.rebuild()
            end,
          },
          ui.text {
            text = Text(
              #files == 0 and 'NoMusicInstalled'
                or pickMode == ListenMode and 'PromptListen'
                or 'PromptChooseMusic'
            ),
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
    -- The song that is marked as the one that plays.
    ---@type integer?
    local shownPlaying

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
      local playing, playlistId = Player.current()
      local isPlaying = playing == path and playlistId == session.id
      local isListening = isPlaying and Player.isListening()
      if isPlaying then shownPlaying = index end
      local tone = missing and 'negative' or isPlaying and 'link' or nil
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
        Widgets.clipped(scope, label, width - ButtonsWidth, tone),
        Widgets.listen(scope, {
          listening = isListening,
          enabled = not missing and MusicSettings.MusicEnabled,
          onActivate = function()
            if isListening then
              Player.stop()
            else
              Player.listen(tracks, index, session.id)
            end
          end,
        }),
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
    local wasEnabled = MusicSettings.MusicEnabled

    function markPlaying()
      local before = shownPlaying
      shownPlaying = nil
      if wasEnabled ~= MusicSettings.MusicEnabled then
        wasEnabled = MusicSettings.MusicEnabled
        for index = 1, #tracks do
          refill(index)
        end
        return
      end

      if before then refill(before) end
      local playing, playlistId = Player.current()
      if playlistId ~= session.id then return end
      for index = 1, #tracks do
        if tracks[index] == playing and index ~= before then refill(index) end
      end
    end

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
    markPlaying = nil
    if browsing then return buildBrowser(ui, size) end
    return buildTracks(ui, size)
  end

  return page
end
