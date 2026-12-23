---@module 'doc.s3maphoreTypes'
---@omw-context player

---The Tracks tab: the playlist's files in order, and a browser for the installed music.

local util = require 'openmw.util'
local vfs = require 'openmw.vfs'

local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local StrFormat, StrLower, StrMatch, TableInsert, TableRemove, TableSort =
  string.format, string.lower, string.match, table.insert, table.remove, table.sort

local UtilVector2 = util.vector2

local MusicFolder = 'music/'
local Extensions = { flac = true, mp3 = true, ogg = true, wav = true, xwm = true }

local ButtonsWidth = 222
local ClearWidth, RowHeight, SearchHeight = 28, 20, 24

---@type string[]?
local musicFiles

---@return string[]
local function installedMusic()
  if musicFiles then return musicFiles end

  musicFiles = {}
  for path in vfs.pathsWithPrefix(MusicFolder) do
    local extension = StrMatch(path, '%.(%w+)$')
    if extension and Extensions[StrLower(extension)] then musicFiles[#musicFiles + 1] = path end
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
    for index = 1, #tracks do
      used[StrLower(tracks[index])] = index
    end
    for index = 1, #files do
      items[index] = {
        name = files[index],
        label = files[index]:sub(#MusicFolder + 1),
        secondary = used[StrLower(files[index])] and 'Added' or '',
      }
    end

    local listHeight = size.y - Widgets.LineHeight - SearchHeight - 2 * Widgets.Gap

    return {
      Widgets.line(ui, {
        name = 'browser',
        width = size.x,
        centered = true,
        children = {
          Widgets.action(ui, {
            name = 'done',
            label = 'Done',
            onActivate = function() browse(false) end,
          }),
          ui.text {
            text = #files == 0 and 'No music files are installed.'
              or 'Pick files to add them. Pick one again to take it out.',
          },
        },
      }),
      ui.searchableList {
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
          context.changed()
          context.rebuild()
          return true
        end,
      },
    }
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  local function buildTracks(ui, size)
    local tracks = session.working.properties.tracks
    local width = size.x - Widgets.ScrollBarSpace

    ---@param index integer
    ---@param by integer
    ---@return nil
    local function move(index, by)
      tracks[index], tracks[index + by] = tracks[index + by], tracks[index]
      context.changed()
      context.rebuild()
      -- Keyboard focus goes with the track, so the same button can be pressed again.
      local at = index + by
      local buttons = moveButtons[at]
      if buttons then
        local up = by < 0 and at > 1 or at == #tracks
        context.refocus(up and buttons.up or buttons.down)
      end
    end

    ---@param index integer
    ---@return openmw.ui.Layout
    local function renderTrack(index)
      local path = tracks[index]
      local missing = not vfs.fileExists(path)
      local label = StrFormat(missing and '%d. %s (missing)' or '%d. %s', index, path)
      local up = Widgets.action(ui, {
        name = 'up',
        label = 'Up',
        enabled = index > 1,
        onActivate = function() move(index, -1) end,
      })
      local down = Widgets.action(ui, {
        name = 'down',
        label = 'Down',
        enabled = index < #tracks,
        onActivate = function() move(index, 1) end,
      })
      moveButtons[index] = { up = up, down = down }

      return Widgets.line(ui, {
        name = StrFormat('track_%d', index),
        width = width,
        children = {
          Widgets.clipped(ui, label, width - ButtonsWidth, missing and 'negative' or nil),
          up,
          down,
          Widgets.action(ui, {
            name = 'remove',
            label = 'Remove',
            onActivate = function()
              TableRemove(tracks, index)
              context.changed()
              context.rebuild()
            end,
          }),
        },
      })
    end

    moveButtons = {}

    local summary = 'No tracks yet. An empty playlist never plays.'
    if #tracks > 0 then summary = StrFormat(#tracks == 1 and '%d track' or '%d tracks', #tracks) end

    return {
      Widgets.line(ui, {
        name = 'summary',
        width = size.x,
        centered = true,
        children = {
          Widgets.action(ui, {
            name = 'addTracks',
            label = 'Add tracks',
            onActivate = function() browse(true) end,
          }),
          ui.text { text = summary },
        },
      }),
      ui.list {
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
      },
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
