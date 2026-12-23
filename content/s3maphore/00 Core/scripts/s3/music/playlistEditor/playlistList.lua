---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlists of one category, to search and pick from.

local util = require 'openmw.util'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local MusicManager = require 'scripts.s3.music.musicManager'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local StrFormat, StrLower, TableSort = string.format, string.lower, table.sort

local UtilVector2 = util.vector2

-- The last is only offered while there is something in it.
local Missing = 'Missing'
local Categories = { 'Explore', 'Battle', 'Special', Missing }
-- The search field and the button that clears it.
local SearchHeight, ClearWidth = 24, 28
-- What a list item leaves above and below its text, and on either side of it.
local ItemPadding = 2
-- The room for what is said beside a name that has something said beside it.
local StatusWidth = 56

---@param id string
---@return string
local function displayName(id)
  local metadata = MusicManager.playlistMetadata.getPlaylistMetadata(id)
  return metadata and metadata.title or id
end

---The playlists of a category by the name shown, and by ID where two share one.
---@param category string
---@return table[]
local function sortedRows(category)
  local rows, names = Catalog.rows(category), {}
  for index = 1, #rows do
    names[rows[index]] = StrLower(displayName(rows[index].id))
  end
  TableSort(
    rows,
    ---@param left table
    ---@param right table
    ---@return boolean
    function(left, right)
      if names[left] == names[right] then return left.id < right.id end
      return names[left] < names[right]
    end
  )
  return rows
end

---@param row table
---@return string
local function statusOf(row)
  if row.status then return row.status end

  local entry = Catalog.entry(row.id)
  local active = entry and entry.properties.active
  if active == nil then active = row.playlist.active end
  if active == false then return 'Off' end
  return entry and Catalog.source(row.id) and 'Edited' or ''
end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorList
return function(context)
  local category, offset, query = 1, 0, ''

  local list = { displayName = displayName }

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

  ---@return string?
  function list.first()
    local rows = sortedRows(Categories[category])
    return rows[1] and rows[1].id
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function list.build(ui, size)
    local labels = {}
    for index = 1, #Categories do
      local name = Categories[index]
      if name ~= Missing or index == category or #Catalog.rows(name) > 0 then
        labels[#labels + 1] = name
      end
    end

    local textSize = Widgets.textSize(ui)
    local rowWidth = size.x - Widgets.ScrollBarSpace

    local rows, items, heights = sortedRows(Categories[category]), {}, {}
    for index = 1, #rows do
      local row = rows[index]
      local label, status = displayName(row.id), statusOf(row)
      local labelWidth = rowWidth - 2 * ItemPadding - (status ~= '' and StatusWidth or 0)
      local textHeight = Widgets.lineCount(label, labelWidth, textSize) * textSize
      heights[index] = textHeight + 2 * ItemPadding
      items[index] = {
        name = row.id,
        label = label,
        labelProps = {
          autoSize = false,
          multiline = true,
          size = UtilVector2(labelWidth, textHeight),
          wordWrap = true,
        },
        secondary = status,
        selected = row.id == context.session.id,
        props = { autoSize = false, size = UtilVector2(rowWidth, heights[index]) },
      }
    end

    local listHeight = size.y - 2 * Widgets.LineHeight - SearchHeight - 3 * Widgets.Gap

    return {
      ui.tabs {
        name = 'category',
        items = labels,
        selected = category,
        joined = true,
        props = { size = UtilVector2(size.x, Widgets.LineHeight) },
        ---@param index integer
        ---@return nil
        onSelect = function(index)
          category, offset, query = index, 0, ''
          context.rebuildList()
        end,
      },
      ui.searchableList {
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
      },
      Widgets.line(ui, {
        name = 'new',
        width = size.x,
        children = {
          Widgets.action(ui, {
            name = 'new',
            label = 'New playlist',
            enabled = Catalog.documentDiagnostic() == nil,
            onActivate = context.startNew,
          }),
        },
      }),
    }
  end

  return list
end
