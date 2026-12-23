---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlists of one category, to search and pick from.

local util = require 'openmw.util'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local MusicManager = require 'scripts.s3.music.musicManager'
local PlaylistSets = require 'scripts.s3.music.playlistSets'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local StrFormat, StrLower, TableSort = string.format, string.lower, table.sort

local UtilVector2 = util.vector2

-- Some are only offered while there is something in them.
local Categories = { 'Explore', 'Battle', 'Special', 'Stinger', 'Missing' }
local Occasional = { Missing = true, Stinger = true }
-- The search field and the button that clears it.
local SearchHeight, ClearWidth = 24, 28
-- What a button is wider than its label.
local ButtonPadding = 24
-- What a list item leaves above and below its text, and on either side of it.
local ItemPadding = 2
-- The room for what is said beside a name that has something said beside it.
local StatusWidth = 74
-- What the color of a name says, and no word beside it.
local StatusTones = { Edited = 'positive', NoMusic = 'negative' }

---@param id string
---@return string
local function displayName(id)
  local metadata = MusicManager.playlistMetadata.getPlaylistMetadata(id)
  return metadata and metadata.title or id
end

---Put playlists in order of the name shown, and of ID where two share one.
---@param rows S3maphorePlaylistRow[]
---@return S3maphorePlaylistRow[]
local function sorted(rows)
  local names = {}
  for index = 1, #rows do
    names[rows[index]] = StrLower(displayName(rows[index].id))
  end
  TableSort(
    rows,
    ---@param left S3maphorePlaylistRow
    ---@param right S3maphorePlaylistRow
    ---@return boolean
    function(left, right)
      if names[left] == names[right] then return left.id < right.id end
      return names[left] < names[right]
    end
  )
  return rows
end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorList
return function(context)
  local category, offset, query = 1, 0, ''
  -- Whether the playlists none of whose music is installed are listed too.
  local showSilent = false

  -- The list on screen. Its own callbacks must not hold it: that would keep every list ever built.
  ---@type { items: H3UI.ListItemOptions[], rows: S3maphorePlaylistRow[], scroller: H3.CollectionScroller }?
  local shown

  local list = { displayName = displayName }

  ---Mark the playlist that is open.
  ---@return nil
  function list.markSelected()
    if not shown then return end

    for index = 1, #shown.rows do
      shown.items[index].selected = shown.rows[index].id == context.session.id
    end
    shown.scroller.refresh()
  end

  ---Show the category a playlist is in.
  ---@param id string
  ---@return nil
  function list.reveal(id)
    local wanted = Catalog.section(id)
    for index = 1, #Categories do
      if Categories[index] == wanted and index ~= category then
        category, offset, query = index, 0, ''
      end
    end
  end

  ---The playlists of the category in order, without those whose add-on is off: the Add-ons page has
  ---them.
  ---@return S3maphorePlaylistRow[]
  local function available()
    local all, rows = Catalog.sections()[Categories[category]], {}
    for index = 1, #all do
      if PlaylistSets.allows(all[index].id) then rows[#rows + 1] = all[index] end
    end
    return sorted(rows)
  end

  ---The first playlist that has something to play, or else the first of all.
  ---@return string?
  function list.first()
    local rows = available()
    for index = 1, #rows do
      if rows[index].status ~= 'NoMusic' then return rows[index].id end
    end
    return rows[1] and rows[1].id
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function list.build(ui, size)
    local sections, labels = Catalog.sections(), {}
    local offered, selectedTab = {}, 1
    for index = 1, #Categories do
      local name = Categories[index]
      if not Occasional[name] or index == category or #sections[name] > 0 then
        labels[#labels + 1], offered[#offered + 1] = Text(StrFormat('Category_%s', name)), index
        if index == category then selectedTab = #offered end
      end
    end

    local textSize = Widgets.textSize(ui)
    local rowWidth = size.x - Widgets.ScrollBarSpace

    local all, rows, items, heights = available(), {}, {}, {}
    local silent = 0
    for index = 1, #all do
      local row = all[index]
      -- One made here is on its way to having music, and the open one is always on show.
      if row.status == 'NoMusic' and not row.isNew and row.id ~= context.session.id then
        silent = silent + 1
        if showSilent then rows[#rows + 1] = row end
      else
        rows[#rows + 1] = row
      end
    end

    for index = 1, #rows do
      local row = rows[index]
      local label, isOff = displayName(row.id), row.status == 'Off'
      local tone = StatusTones[row.status]
      local isSaid = row.status ~= '' and not isOff and not tone
      local status = isSaid and Text(StrFormat('Status_%s', row.status)) or ''
      local labelWidth = rowWidth - 2 * ItemPadding - (isSaid and StatusWidth or 0)
      local textHeight = Widgets.lineCount(label, labelWidth, textSize) * textSize
      heights[index] = textHeight + 2 * ItemPadding
      items[index] = {
        name = row.id,
        label = label,
        labelProps = {
          alpha = isOff and Widgets.DisabledAlpha or nil,
          autoSize = false,
          multiline = true,
          size = UtilVector2(labelWidth, textHeight),
          wordWrap = true,
        },
        secondary = status,
        tone = tone,
        selected = row.id == context.session.id,
        props = { autoSize = false, size = UtilVector2(rowWidth, heights[index]) },
      }
    end

    local newLabel = Text 'NewPlaylist'
    local silentLabel = Text(showSilent and 'HideSilent' or 'ShowSilent')
    local isWide = silent == 0
      or Widgets.fits(
        ui,
        StrFormat('%s%s', newLabel, silentLabel),
        size.x - 2 * ButtonPadding - Widgets.Gap
      )
    local footerHeight = isWide and Widgets.LineHeight or 2 * Widgets.LineHeight + Widgets.Gap
    local listHeight = size.y - footerHeight - Widgets.LineHeight - SearchHeight - 3 * Widgets.Gap

    local newButton = Widgets.action(ui, {
      name = 'new',
      label = newLabel,
      enabled = Catalog.documentDiagnostic() == nil,
      onActivate = context.startNew,
    })
    local silentButton = silent > 0
        and Widgets.action(ui, {
          name = 'silent',
          label = silentLabel,
          tone = 'muted',
          onActivate = function()
            showSilent = not showSilent
            context.rebuildList()
          end,
        })
      or nil

    local results = ui.searchableList {
      name = 'playlists',
      gap = Widgets.Gap,
      items = items,
      query = query,
      scroll = true,
      windowed = true,
      ---@param index integer
      ---@return number
      itemHeight = function(index) return heights[index] end,
      offset = offset,
      inputProps = { size = UtilVector2(size.x - ClearWidth, SearchHeight) },
      listProps = { gap = Widgets.ListGap, size = UtilVector2(size.x, listHeight) },
      ---@param item H3UI.ListItemOptions
      ---@param index integer
      ---@return string
      text = function(item, index) return StrFormat('%s %s', item.label, rows[index].id) end,
      ---@param value string
      ---@return nil
      onQueryChange = function(value) query = value end,
      ---@param value number
      ---@return nil
      onScroll = function(value) offset = value end,
      ---@param _ H3UI.ListItemOptions
      ---@param index integer
      ---@return boolean
      onActivate = function(_, index)
        context.select(rows[index].id)
        return true
      end,
    }
    shown = { items = items, rows = rows, scroller = ui.scroller(results) }

    return {
      ui.tabs {
        name = 'category',
        items = labels,
        selected = selectedTab,
        joined = true,
        props = { size = UtilVector2(size.x, Widgets.LineHeight) },
        ---@param index integer
        ---@return nil
        onSelect = function(index)
          category, offset, query = offered[index], 0, ''
          context.browse(list.first())
        end,
      },
      results,
      Widgets.line(ui, {
        name = 'new',
        width = size.x,
        children = { newButton, isWide and silentButton or nil },
      }),
      not isWide and Widgets.line(ui, {
        name = 'more',
        width = size.x,
        children = { silentButton },
      }) or nil,
    }
  end

  return list
end
