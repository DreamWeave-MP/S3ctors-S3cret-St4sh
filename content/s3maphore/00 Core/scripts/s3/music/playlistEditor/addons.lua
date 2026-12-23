---@module 'doc.s3maphoreTypes'
---@omw-context player

---The Add-ons view: the sets that playlists are shipped in, what each needs, and a switch for it.
---What went wrong with the playlist files is explained here too.

local LoadProblems = require 'scripts.s3.music.loadProblems'
local MusicManager = require 'scripts.s3.music.musicManager'
local PlaylistSets = require 'scripts.s3.music.playlistSets'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'
local util = require 'openmw.util'

local StrFormat, TableConcat = string.format, table.concat

local UtilVector2 = util.vector2

local ItemPadding, StatusWidth, SwitchWidth = 2, 72, 60

-- The entry that is not a set, but explains what went wrong.
local Problems = {}

---@param sets S3maphorePlaylistSet[]
---@return string
local function titles(sets)
  local names = {}
  for index = 1, #sets do
    names[index] = sets[index].title
  end
  if #names < 2 then return names[1] or '' end
  local last = names[#names]
  names[#names] = nil
  return Text('ListAnd', { items = TableConcat(names, Text 'ListSeparator'), last = last })
end

---Whether a set plays, and with what, in a sentence.
---@param on boolean
---@param songs integer
---@return string text
---@return string? tone
local function describe(on, songs)
  if songs == 0 then
    if on then return Text 'SetOnWithoutMusic', 'negative' end
    return Text 'SetOffWithoutMusic', 'muted'
  end
  if on then return Text('SetOn', { count = songs }) end
  return Text('SetOff', { count = songs }), 'muted'
end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorAddons
return function(context)
  local listOffset, bodyOffset = 0, 0
  -- The title of the set or group that is open, or Problems.
  ---@type string|table|nil
  local selected

  -- The set of a group to scroll to.
  ---@type string?
  local revealing

  local addons = {}

  ---What the list shows: each group of sets, or a set that is in none, by title.
  ---@return S3maphorePlaylistEditorAddon[]
  local function entries()
    local sets, result = PlaylistSets.all(), {}
    if #LoadProblems.all() > 0 then
      result[1] = { key = Problems, sets = {}, title = Text 'Problems' }
    end

    for index = 1, #sets do
      local set = sets[index]
      local title, last = set.group or set.title, result[#result]
      if set.group and last and last.key == title then
        last.sets[#last.sets + 1] = set
      else
        result[#result + 1] =
          { grouped = set.group ~= nil, key = title, sets = { set }, title = title }
      end
    end
    return result
  end

  ---@return S3maphorePlaylistEditorAddon?
  local function current()
    local all = entries()
    for index = 1, #all do
      if all[index].key == selected then return all[index] end
    end
    return all[1]
  end

  ---@param addon S3maphorePlaylistEditorAddon
  ---@param bySet table<string, S3maphorePlaylist[]>
  ---@return integer on How many of its sets are on
  ---@return integer songs
  local function tally(addon, bySet)
    local on, playlists = 0, {}
    for index = 1, #addon.sets do
      local set = addon.sets[index]
      if PlaylistSets.isOn(set.id) then on = on + 1 end
      local own = bySet[set.id] or {}
      for playlistIndex = 1, #own do
        playlists[#playlists + 1] = own[playlistIndex]
      end
    end
    return on, PlaylistSets.countSongs(playlists)
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function addons.buildList(ui, size)
    local all, open = entries(), current()
    local bySet, textSize = PlaylistSets.playlists(), Widgets.textSize(ui)
    local rowWidth = size.x - Widgets.ScrollBarSpace

    local children, bottom = {}, 0
    for index = 1, #all do
      local addon = all[index]
      local isOpen = open ~= nil and addon.key == open.key
      local status, tone
      if addon.key == Problems then
        status = StrFormat('%d', #LoadProblems.all())
      else
        local on, songs = tally(addon, bySet)
        local plays = on > 0 and songs > 0
        status = Text(plays and 'Status_On' or on > 0 and 'Status_NoMusic' or 'Status_Off')
        tone = not plays and not isOpen and 'muted' or nil
      end

      local labelWidth = rowWidth - 2 * ItemPadding - StatusWidth
      local textHeight = Widgets.lineCount(addon.title, labelWidth, textSize) * textSize
      local height = textHeight + 2 * ItemPadding
      children[index] = ui.listItem {
        name = StrFormat('addon%d', index),
        label = addon.title,
        labelProps = {
          autoSize = false,
          multiline = true,
          size = UtilVector2(labelWidth, textHeight),
          wordWrap = true,
        },
        secondary = status,
        tone = tone,
        selected = isOpen,
        props = {
          autoSize = false,
          position = UtilVector2(0, bottom),
          size = UtilVector2(rowWidth, height),
        },
        ---@return boolean
        onActivate = function()
          selected, bodyOffset = addon.key, 0
          context.rebuildList()
          context.rebuild()
          return true
        end,
      }
      bottom = bottom + height + Widgets.ListGap
    end

    return {
      ui.scroll {
        name = 'addons',
        contentSize = bottom,
        offset = listOffset,
        ---@param value number
        ---@return nil
        onScroll = function(value) listOffset = value end,
        step = 2 * Widgets.LineHeight,
        props = { size = size },
        children = children,
      },
    }
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function addons.buildHeader(ui, size)
    local addon = current()
    if not addon then return {} end

    ---@param name string
    ---@param children openmw.ui.LayoutOrElement[]
    ---@return openmw.ui.Layout
    local function line(name, children)
      return Widgets.line(ui, { name = name, width = size.x, centered = true, children = children })
    end

    local title = line('title', { ui.text { role = 'title', text = addon.title } })
    if addon.key == Problems then
      return {
        title,
        line('note', { ui.text { text = Text 'ProblemsNote' } }),
      }
    end

    ---@param on boolean
    ---@return nil
    local function switchAll(on)
      for index = 1, #addon.sets do
        PlaylistSets.switch(addon.sets[index].id, on)
      end
    end

    local on, songs = tally(addon, PlaylistSets.playlists())
    local text, tone = describe(on > 0, songs)
    if addon.grouped then
      return {
        title,
        line('actions', {
          Widgets.action(ui, {
            name = 'allOn',
            label = Text 'SwitchAllOn',
            enabled = on < #addon.sets,
            onActivate = function() switchAll(true) end,
          }),
          Widgets.action(ui, {
            name = 'allOff',
            label = Text 'SwitchAllOff',
            enabled = on > 0,
            onActivate = function() switchAll(false) end,
          }),
        }),
        line('note', {
          ui.text {
            text = Text('SetsOn', { all = #addon.sets, count = songs, on = on }),
          },
        }),
      }
    end

    return {
      title,
      line('actions', {
        ui.toggle {
          name = 'switch',
          value = on > 0,
          onLabel = Text 'Status_On',
          offLabel = Text 'Status_Off',
          onChange = switchAll,
        },
      }),
      line('note', { ui.text { text = text, tone = tone } }),
    }
  end

  ---What a set is and needs, and which others it gets in the way of.
  ---@param sheet S3maphorePlaylistEditorSheet
  ---@param set S3maphorePlaylistSet
  ---@param songs integer
  ---@return nil
  local function addAbout(sheet, set, songs)
    if set.description then sheet.paragraph('description', set.description) end
    local needs = set.needs or {}
    for index = 1, #needs do
      local need = needs[index]
      sheet.paragraph(
        StrFormat('needs%d', index),
        Text(index == 1 and 'SetNeeds' or 'SetNeedsOr', { needs = need.name }),
        songs == 0 and 'negative' or 'muted'
      )
      if need.link then sheet.copyText(StrFormat('link%d', index), need.link) end
    end

    local under, over = PlaylistSets.rivals(set.id)
    if #under > 0 then
      sheet.paragraph(
        'under',
        Text(
          PlaylistSets.isOn(set.id) and 'SetReplaces' or 'SetWouldReplace',
          { sets = titles(under) }
        )
      )
    end
    if #over > 0 then
      sheet.paragraph('over', Text('SetReplacedBy', { count = #over, sets = titles(over) }))
    end
  end

  ---The playlists of a set, each of which opens in the other view.
  ---@param ui H3UI.Scope
  ---@param sheet S3maphorePlaylistEditorSheet
  ---@param set S3maphorePlaylistSet
  ---@param playlists S3maphorePlaylist[]
  ---@return nil
  local function addPlaylists(ui, sheet, set, playlists)
    if #playlists == 0 then return end

    sheet.paragraph(StrFormat('heading_%s', set.id), Text 'SetPlaylists', 'muted')
    sheet.open(0, 0)
    for index = 1, #playlists do
      local id = playlists[index].id
      sheet.line(StrFormat('%s_playlist%d', set.id, index), {
        ui.listItem {
          name = 'open',
          label = MusicManager.playlistMetadata.getPlaylistDisplayName(id),
          ---@return boolean
          onActivate = function()
            context.show(id)
            return true
          end,
        },
      })
    end
    sheet.close()
  end

  ---@param ui H3UI.Scope
  ---@param sheet S3maphorePlaylistEditorSheet
  ---@return nil
  local function addProblems(ui, sheet)
    local problems = LoadProblems.all()
    for index = 1, #problems do
      local problem = problems[index]
      sheet.open(0, Widgets.ListGap)
      sheet.line('file', { Widgets.clipped(ui, problem.file, sheet.width()) })
      sheet.paragraph('reason', problem.reason, 'negative')
      if problem.detail then sheet.paragraph('detail', problem.detail, 'muted') end
      sheet.close()
    end
    sheet.paragraph('advice', Text 'ProblemsAdvice')
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function addons.buildBody(ui, size)
    local addon, sheet, bySet = current(), Widgets.sheet(ui, size), PlaylistSets.playlists()
    if not addon then return { Widgets.caption(ui, Text 'NoAddons', size.x) } end

    if addon.key == Problems then
      addProblems(ui, sheet)
    elseif addon.grouped then
      for index = 1, #addon.sets do
        local set = addon.sets[index]
        local on, songs = PlaylistSets.isOn(set.id), PlaylistSets.countSongs(bySet[set.id])
        if set.id == revealing then bodyOffset = sheet.bottom() end
        sheet.open(0, Widgets.ListGap)
        sheet.line(StrFormat('set_%s', set.id), {
          Widgets.clipped(ui, set.title, sheet.width() - SwitchWidth - Widgets.Gap),
          ui.toggle {
            name = 'switch',
            value = on,
            onLabel = Text 'Status_On',
            offLabel = Text 'Status_Off',
            ---@param value boolean
            ---@return nil
            onChange = function(value) PlaylistSets.switch(set.id, value) end,
          },
        })
        local text, tone = describe(on, songs)
        sheet.paragraph('state', text, tone)
        addAbout(sheet, set, songs)
        addPlaylists(ui, sheet, set, bySet[set.id] or {})
        sheet.close()
      end
    else
      local set = addon.sets[1]
      addAbout(sheet, set, PlaylistSets.countSongs(bySet[set.id]))
      addPlaylists(ui, sheet, set, bySet[set.id] or {})
    end

    revealing = nil
    return {
      sheet.build {
        name = 'addon',
        offset = bodyOffset,
        ---@param value number
        ---@return nil
        onScroll = function(value) bodyOffset = value end,
      },
    }
  end

  ---Open the set a playlist is in.
  ---@param setId string
  ---@return nil
  function addons.reveal(setId)
    local set = MusicManager.playlistMetadata.getSet(setId)
    if set then
      selected, bodyOffset, revealing = set.group or set.title, 0, setId
    end
  end

  return addons
end
