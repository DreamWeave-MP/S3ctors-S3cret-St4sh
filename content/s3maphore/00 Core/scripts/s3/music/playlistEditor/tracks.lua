---@module 'doc.s3maphoreTypes'
---@omw-context player

---The "Songs" tab: the playlist's files in order, and a browser for the installed music.

local openmwUi = require 'openmw.ui'
local util = require 'openmw.util'
local vfs = require 'openmw.vfs'

local MusicSettings = require 'scripts.s3.music.musicSettings'
local Player = require 'scripts.s3.music.player'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'
local addDetailFields = require 'scripts.s3.music.playlistEditor.detailFields'
local Registry = require('scripts.s3.music.musicManager').playlistMetadata

local MathMin, StrFormat, StrLower, StrSub, TableConcat, TableInsert, TableRemove, TableSort =
  math.min,
  string.format,
  string.lower,
  string.sub,
  table.concat,
  table.insert,
  table.remove,
  table.sort

local UtilVector2 = util.vector2

local MusicFolder = 'music/'
local IsTrack = require('scripts.s3.music.util').isTrack

local DetailFields = { 'title', 'artist', 'composer', 'album', 'year' }
-- What picking a song in the browser does.
local PickModes = { Text 'PickAdds', Text 'PickPlays' }
local ListenMode = 2
local ClearWidth, PickWidth, RowHeight, SearchHeight = 28, 130, 20, 24
-- What a button is wider than its label.
local ButtonPadding = 24
-- The buttons above the songs, in order. Those after the third go below where they do not all fit.
local ButtonLabels = {
  Text 'AddSongs',
  Text 'Listen',
  Text 'CopyTo',
  Text 'MoveUp',
  Text 'MoveDown',
  Text 'Details',
  Text 'Remove',
}
local FirstButtons = 3

---@type string[]?
local musicFiles

---Every song in the music folders, those that nothing gives a name to first: the player's own are
---among them.
---@return string[]
local function installedMusic()
  if musicFiles then return musicFiles end

  local isNamed = {}
  musicFiles = {}
  for path in vfs.pathsWithPrefix(MusicFolder) do
    if IsTrack(path) then
      musicFiles[#musicFiles + 1] = path
      isNamed[path] = Registry.getTrackMetadata(path) ~= nil
        and not Registry.isEdited('tracks', path)
    end
  end
  TableSort(
    musicFiles,
    ---@param left string
    ---@param right string
    ---@return boolean
    function(left, right)
      if isNamed[left] == isNamed[right] then return left < right end
      return isNamed[right]
    end
  )
  return musicFiles
end

---What a song is called, and by whom.
---@param path string
---@param details S3maphoreDetails|S3maphoreTrackMetadata
---@return string
local function nameOf(path, details)
  local song = details.title or Registry.getTrackDisplayName(path)
  return details.artist and Text('SongBy', { artist = details.artist, song = song }) or song
end

-- What the browser calls each file, and what its search looks through. Good for one revision of the
-- metadata: there can be a thousand.
---@type { names: string[], revision: integer, texts: string[] }?
local described

---@param files string[]
---@return string[] names
---@return string[] texts
local function describeFiles(files)
  local revision = Registry.revision()
  if described and described.revision == revision then return described.names, described.texts end

  local names, texts = {}, {}
  for index = 1, #files do
    local path = StrSub(files[index], #MusicFolder + 1)
    local details = Registry.getTrackMetadata(files[index])
    names[index] = details and nameOf(files[index], details) or path
    texts[index] = StrFormat('%s %s %s', names[index], path, details and details.album or '')
  end
  described = { names = names, revision = revision, texts = texts }
  return names, texts
end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorPage
return function(context)
  local session = context.session

  local browsing, pickMode = false, 1
  -- The song whose details are open.
  ---@type string?
  local openSong
  local detailsOffset = 0
  -- Marks the song that plays in the list on screen. Replaced with every list.
  ---@type fun()?
  local markPlaying
  -- The song the buttons are for, by its place in the playlist. None is 0.
  local picked = 0
  -- Whether the next playlist the player picks gets that song.
  local isCopying = false
  -- The list of songs on screen, which its own callbacks must not hold either.
  ---@type H3.CollectionScroller?
  local songRows
  -- The list of files on screen. Its own callbacks must not hold it: that would keep every list
  -- ever built.
  ---@type H3.CollectionScroller?
  local fileRows
  local browserOffset, offset, query = 0, 0, ''

  local page = {}

  ---@return nil
  function page.reset()
    browsing, browserOffset, offset, query, pickMode = false, 0, 0, '', 1
    openSong, picked, isCopying = nil, 0, false
  end

  ---@return string? path
  ---@return string? name
  function page.copying()
    local path = isCopying and session.working and session.working.properties.tracks[picked]
    if not path then return end
    return path, session.song(path).title or Registry.getTrackDisplayName(path)
  end

  ---@return nil
  function page.stopCopying() isCopying = false end

  ---@return nil
  local function toggleCopying()
    isCopying = not isCopying
    local path, name = page.copying()
    if path then openmwUi.showMessage(Text('SongCopied', { song = name })) end
    context.rebuild()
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
    isCopying = false
    context.rebuild()
  end

  ---Open the browser, for a playlist that has nothing to play yet.
  ---@return nil
  function page.start() browsing = true end

  ---@param path? string
  ---@return nil
  local function openDetails(path)
    openSong, detailsOffset, isCopying = path, 0, false
    context.rebuild()
  end

  ---@return boolean
  function page.cancel()
    if isCopying then
      toggleCopying()
    elseif openSong then
      openDetails()
    elseif browsing then
      browse(false)
    else
      return false
    end
    return true
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  local function buildDetails(ui, size)
    ---@cast openSong -nil
    local sheet = Widgets.sheet(ui, size)
    sheet.line('actions', {
      Widgets.action(ui, {
        name = 'done',
        label = Text 'Done',
        onActivate = function() openDetails() end,
      }),
      Widgets.action(ui, {
        name = 'restore',
        label = Text 'RestoreDetails',
        enabled = session.songDiffers(openSong),
        onActivate = function()
          session.restoreSong(openSong)
          context.changed()
          context.rebuild()
        end,
      }),
    }, true)
    sheet.paragraph('file', openSong, 'muted')
    addDetailFields(ui, sheet, {
      context = context,
      details = session.song(openSong),
      fields = DetailFields,
    })

    return {
      sheet.build {
        name = 'songDetails',
        offset = detailsOffset,
        ---@param value number
        ---@return nil
        onScroll = function(value) detailsOffset = value end,
      },
    }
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
    local names, texts = describeFiles(files)
    for index = 1, #files do
      items[index] = {
        name = files[index],
        label = names[index],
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
      ---@param _ H3UI.ListItemOptions
      ---@param index integer
      ---@return string
      text = function(_, index) return texts[index] end,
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
          #files == 0 and ui.text { text = Text 'NoMusicInstalled' } or nil,
        },
      }),
      results,
    }
  end

  ---Listen to the song that is picked, or stop if it is what plays.
  ---@return nil
  local function listenToPicked()
    local playing, playlistId = Player.current()
    local tracks = session.working.properties.tracks
    if Player.isListening() and playlistId == session.id and playing == tracks[picked] then
      Player.stop()
    else
      Player.listen(tracks, picked, session.id)
    end
  end

  ---@return nil
  local function removePicked()
    TableRemove(session.working.properties.tracks, picked)
    context.changed()
    context.rebuild()
  end

  ---What the Use and Remove buttons of the player's keyboard or controller do.
  ---@param intent 'use'|'remove'
  ---@return boolean handled
  function page.intent(intent)
    local tracks = session.working.properties.tracks
    if intent == 'use' and picked == 0 then picked = 1 end
    if openSong or browsing or not tracks[picked] then return false end
    if intent == 'use' then
      listenToPicked()
    else
      removePicked()
    end
    return true
  end

  ---The buttons for the song that is picked, and the list to pick it from.
  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  local function buildTracks(ui, size)
    local tracks = session.working.properties.tracks
    picked = MathMin(picked, #tracks)
    isCopying = page.copying() ~= nil

    ---@type fun()
    local redrawButtons

    ---@return nil
    local function redraw()
      redrawButtons()
      if songRows then songRows.refresh() end
    end

    ---@param by integer
    ---@return nil
    local function move(by)
      local at = picked + by
      tracks[picked], tracks[at] = tracks[at], tracks[picked]
      picked = at
      context.changed()
      redraw()
      if songRows then songRows.reveal(at) end
    end

    ---@param scope H3UI.Scope
    ---@return openmw.ui.Layout[]
    local function buttons(scope)
      local path = tracks[picked]
      local playing, playlistId = Player.current()
      return {
        Widgets.action(scope, {
          name = 'addTracks',
          label = Text 'AddSongs',
          onActivate = function() browse(true) end,
        }),
        Widgets.listen(scope, {
          listening = path ~= nil
            and Player.isListening()
            and playing == path
            and playlistId == session.id,
          enabled = path ~= nil and MusicSettings.MusicEnabled and vfs.fileExists(path),
          onActivate = listenToPicked,
        }),
        Widgets.action(scope, {
          name = 'copyTo',
          label = Text 'CopyTo',
          enabled = path ~= nil,
          tone = isCopying and 'link' or nil,
          onActivate = toggleCopying,
        }),
        Widgets.action(scope, {
          name = 'up',
          label = Text 'MoveUp',
          enabled = path ~= nil and picked > 1,
          onActivate = function() move(-1) end,
        }),
        Widgets.action(scope, {
          name = 'down',
          label = Text 'MoveDown',
          enabled = path ~= nil and picked < #tracks,
          onActivate = function() move(1) end,
        }),
        Widgets.action(scope, {
          name = 'details',
          label = Text 'Details',
          enabled = path ~= nil,
          onActivate = function() openDetails(path) end,
        }),
        Widgets.action(scope, {
          name = 'remove',
          label = Text 'Remove',
          enabled = path ~= nil,
          onActivate = removePicked,
        }),
      }
    end

    local count = #ButtonLabels
    local isWide = Widgets.fits(
      ui,
      TableConcat(ButtonLabels),
      size.x - count * ButtonPadding - (count - 1) * Widgets.Gap
    )
    local perRow = isWide and count or FirstButtons
    local buttonsHeight = isWide and Widgets.LineHeight or 2 * Widgets.LineHeight + Widgets.Gap

    ---@param scope H3UI.Scope
    ---@return openmw.ui.Layout[][]
    local function buttonRows(scope)
      local all, result = buttons(scope), { {} }
      for index = 1, #all do
        if index == perRow + 1 then result[2] = {} end
        TableInsert(result[#result], all[index])
      end
      return result
    end

    ---@type openmw.ui.Layout[]
    local rows = {}
    local buttonsElement, buttonsUi = ui.isolate(
      ---@param scope H3UI.Scope
      ---@return openmw.ui.Layout
      function(scope)
        local children = buttonRows(scope)
        for index = 1, #children do
          rows[index] = Widgets.line(scope, {
            name = index == 1 and 'song' or 'songMore',
            width = size.x,
            centered = true,
            children = children[index],
          })
        end
        return scope.column { name = 'buttons', gap = Widgets.Gap, children = rows }
      end
    )
    function redrawButtons()
      local children = buttonRows(buttonsUi)
      for index = 1, #children do
        buttonsUi.setChildren(rows[index], children[index])
      end
    end

    if #tracks == 0 then return { buttonsElement } end

    local list
    local trackList, listUi = ui.isolate(
      ---@param scope H3UI.Scope
      ---@return openmw.ui.Layout
      function(scope)
        ---@param index integer
        ---@return openmw.ui.Layout
        local function renderTrack(index)
          local path = tracks[index]
          local playing, playlistId = Player.current()
          local isPlaying = playing == path and playlistId == session.id
          return scope.listItem {
            name = StrFormat('track_%d', index),
            label = StrFormat('%d. %s', index, nameOf(path, session.song(path))),
            secondary = isPlaying and Text 'SongPlaying'
              or not vfs.fileExists(path) and Text 'Status_Missing'
              or '',
            selected = index == picked,
            ---Picking the song that is picked already plays it.
            ---@return boolean
            onActivate = function()
              if index == picked then
                Player.listen(tracks, index, session.id)
              else
                picked = index
              end
              redraw()
              return true
            end,
          }
        end

        list = scope.list {
          name = 'tracks',
          scroll = true,
          itemHeight = RowHeight,
          itemCount = #tracks,
          renderItem = renderTrack,
          offset = offset,
          ---@param value number
          ---@return nil
          onScroll = function(value) offset = value end,
          props = {
            gap = Widgets.ListGap,
            size = UtilVector2(size.x, size.y - buttonsHeight - Widgets.Gap),
          },
        }
        return list
      end
    )
    songRows = listUi.scroller(list)
    markPlaying = redraw

    return { buttonsElement, trackList }
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function page.build(ui, size)
    markPlaying, songRows = nil, nil
    if openSong then return buildDetails(ui, size) end
    if browsing then return buildBrowser(ui, size) end
    return buildTracks(ui, size)
  end

  return page
end
