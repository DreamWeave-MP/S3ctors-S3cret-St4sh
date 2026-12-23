---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlists of one category, to search and pick from.

local util = require 'openmw.util'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local MusicManager = require 'scripts.s3.music.musicManager'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local StrFormat = string.format

local UtilVector2 = util.vector2

local Categories = { 'Explore', 'Battle', 'Special', 'Missing' }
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
    local rows = Catalog.rows(Categories[category])
    return rows[1] and rows[1].id
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function list.build(ui, size)
    local labels = {}
    for index = 1, #Categories do
      labels[index] = StrFormat('%s (%d)', Categories[index], #Catalog.rows(Categories[index]))
    end

    -- The size the player set, which the theme gives every text.
    local textSize = ui.text({ text = '' }).props.textSize
    local rowWidth = size.x - Widgets.ScrollBarSpace

    local rows, items, heights = Catalog.rows(Categories[category]), {}, {}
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
      Widgets.line(ui, {
        name = 'category',
        width = size.x,
        children = {
          ui.selector {
            name = 'category',
            items = labels,
            selected = category,
            ---@param index integer
            ---@return nil
            onSelect = function(index)
              category, offset, query = index, 0, ''
              context.rebuildList()
            end,
          },
        },
      }),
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
