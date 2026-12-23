---@module 'doc.s3maphoreTypes'
---@omw-context player

---The page for the place the player is in: pick music, say how far it reaches, and it plays there.

local util = require 'openmw.util'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local Dialog = require 'scripts.s3.music.playlistEditor.dialog'
local MusicHere = require 'scripts.s3.music.musicHere'
local MusicManager = require 'scripts.s3.music.musicManager'
local MusicPlaces = require 'scripts.s3.music.musicPlaces'
local MusicSpots = require 'scripts.s3.music.musicSpots'
local RightNow = require 'scripts.s3.music.playlistEditor.rightNow'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local MathFloor, StrFormat, UtilVector2 = math.floor, string.format, util.vector2

local LabelWidth, NumberWidth = 100, 60
local SearchHeight, ClearWidth, ItemPadding = 32, 32, 4
-- How many of the playlists that could play here are shown.
local StackSize = 8
local UsualReach = 2048

---@param id string
---@return string
local function nameOf(id) return MusicManager.playlistMetadata.getPlaylistDisplayName(id) end

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorHere
return function(context)
  local session = context.session
  local chosen, reach, query = 1, UsualReach, ''
  local listOffset, bodyOffset = 0, 0
  ---@type string?
  local failure
  -- Whether to say that the game has to be saved too.
  local justSaved = false

  local here = {}

  ---Start with the smallest place again, which can be another one by now.
  ---@return nil
  function here.reset()
    chosen, failure, justSaved, bodyOffset = 1, nil, false, 0
  end

  ---@return nil
  local function redraw()
    context.rebuildList()
    context.rebuild()
  end

  ---@return S3maphorePlaceAnswer answer
  ---@return S3maphorePlaceAnswer[] all
  local function current()
    local all = MusicHere.answers()
    if not all[chosen] then chosen = 1 end
    return all[chosen], all
  end

  ---@param choice S3maphoreMusicChoice
  ---@return nil
  local function pick(choice)
    context.leaving(function()
      local answer = current()
      local isNew = answer.kind == 'spot' and not answer.spot
      failure = MusicHere.pick(session, answer, choice, reach)
      justSaved = failure == nil
      -- A new spot is the first of what there is to choose from now.
      if isNew and not failure then chosen = 1 end
      redraw()
    end)
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function here.buildList(ui, size)
    local music, items, heights = MusicHere.music(), {}, {}
    local playlist = MusicHere.playlistFor((current()))
    local textSize = Widgets.textSize(ui)
    local rowWidth = size.x - Widgets.ScrollBarSpace
    local labelWidth = rowWidth - 2 * ItemPadding

    for index = 1, #music do
      local choice = music[index]
      local textHeight = Widgets.lineCount(choice.label, labelWidth, textSize) * textSize
      heights[index] = textHeight + 2 * ItemPadding
      items[index] = {
        name = choice.lender or choice.folder,
        label = choice.label,
        labelProps = {
          autoSize = false,
          multiline = true,
          size = UtilVector2(labelWidth, textHeight),
          wordWrap = true,
        },
        selected = playlist ~= nil and MusicHere.plays(playlist, choice),
        props = { autoSize = false, size = UtilVector2(rowWidth, heights[index]) },
      }
    end

    return {
      ui.searchableList {
        name = 'music',
        gap = Widgets.Gap,
        items = items,
        query = query,
        scroll = true,
        windowed = true,
        ---@param index integer
        ---@return number
        itemHeight = function(index) return heights[index] end,
        offset = listOffset,
        inputProps = { size = UtilVector2(size.x - ClearWidth, SearchHeight) },
        listProps = {
          gap = Widgets.ListGap,
          size = UtilVector2(size.x, size.y - SearchHeight - Widgets.Gap),
        },
        ---@param item H3UI.ListItemOptions
        ---@return string
        text = function(item) return item.label end,
        ---@param value string
        ---@return nil
        onQueryChange = function(value) query = value end,
        ---@param value number
        ---@return nil
        onScroll = function(value) listOffset = value end,
        ---@param _ H3UI.ListItemOptions
        ---@param index integer
        ---@return boolean
        onActivate = function(_, index)
          pick(music[index])
          return true
        end,
      },
    }
  end

  ---Why the music that was picked does not play, when it does not.
  ---@return string? text
  ---@return string? tone
  local function status()
    if failure then return failure, 'negative' end
    if justSaved then return Text 'NoteSaved', 'muted' end
    local id = MusicHere.playlistFor((current()))
    if not id then return end
    local _, reason = RightNow.describe {
      id = id,
      dirty = function() return false end,
      saved = Catalog.draft(id),
    }
    return reason, 'muted'
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function here.buildHeader(ui, size)
    ---@param name string
    ---@param text string
    ---@param role? string
    ---@param tone? string
    ---@return openmw.ui.Layout
    local function line(name, text, role, tone)
      return Widgets.line(ui, {
        name = name,
        width = size.x,
        centered = true,
        children = { ui.text { role = role, text = text, tone = tone } },
      })
    end

    local children = { line('title', MusicHere.name(), 'title') }
    local place = MusicPlaces.current()
    local distance = place and MusicPlaces.edge(place)
    if distance and distance > 0 then
      children[2] = line('edge', Text('EdgeDistance', { distance = MathFloor(distance) }))
    end
    local reason, tone = status()
    if reason then children[#children + 1] = line('reason', reason, nil, tone) end
    return children
  end

  ---@param answer S3maphorePlaceAnswer
  ---@param id string
  ---@return nil
  local function confirmRemove(answer, id)
    Dialog.open {
      title = Text 'DeleteTitle',
      body = { Text('DeleteBody', { playlist = nameOf(id) }) },
      actions = {
        { name = 'cancel', label = Text 'Cancel' },
        {
          name = 'confirm',
          label = Text 'Delete',
          tone = 'negative',
          onActivate = function()
            MusicHere.remove(session, answer)
            here.reset()
            redraw()
          end,
        },
      },
    }
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function here.buildBody(ui, size)
    local sheet = Widgets.sheet(ui, size)
    local answer, all = current()
    local id = MusicHere.playlistFor(answer)

    sheet.open()
    local fieldWidth = sheet.width() - LabelWidth - Widgets.Gap

    local labels = {}
    for index = 1, #all do
      labels[index] = all[index].label
    end
    local places, placesHeight = Widgets.selector(ui, {
      name = 'where',
      width = fieldWidth,
      items = labels,
      selected = chosen,
      ---@param index integer
      ---@return nil
      onSelect = function(index)
        chosen, failure, justSaved = index, nil, false
        redraw()
      end,
    })
    sheet.line(
      'whereLine',
      { Widgets.clipped(ui, Text 'Question_Where', LabelWidth), places },
      false,
      placesHeight
    )

    if answer.kind == 'spot' then
      local spot = answer.spot and MusicSpots.get(answer.spot)
      local radius = spot and spot.radius or reach

      ---@param name string
      ---@param label string
      ---@param isMore boolean
      ---@return openmw.ui.Layout
      local function stepper(name, label, isMore)
        local changed = MusicSpots.nextReach(radius, isMore)
        return Widgets.action(ui, {
          name = name,
          label = label,
          labels = { '-', '+' },
          enabled = changed ~= nil,
          onActivate = function()
            if spot then
              MusicSpots.reach(spot.id, changed)
            else
              reach = changed
            end
            context.rebuild()
          end,
        })
      end
      sheet.line('reachLine', {
        Widgets.clipped(ui, Text 'SpotReach', LabelWidth),
        stepper('less', '-', false),
        Widgets.centeredText(ui, StrFormat('%d', radius), NumberWidth),
        stepper('more', '+', true),
      })
    end

    if id then
      sheet.line('nameLine', {
        Widgets.clipped(ui, Text 'DetailTitle', LabelWidth),
        (
          Widgets.textField(ui, {
            name = 'spotName',
            value = nameOf(id),
            width = fieldWidth,
            problemWidth = 0,
            ---@param text string
            ---@return nil
            onChange = function(text) MusicHere.rename(session, answer, id, text) end,
          })
        ),
      })
      sheet.line('actions', {
        Widgets.action(ui, {
          name = 'edit',
          label = Text 'EditPlaylist',
          onActivate = function() context.show(id) end,
        }),
        Widgets.action(ui, {
          name = 'remove',
          label = Text 'Delete',
          onActivate = function() confirmRemove(answer, id) end,
        }),
      })
    end
    sheet.close()

    local stack = RightNow.stack(StackSize)
    if #stack > 0 then
      sheet.open(0, 0)
      for index = 1, #stack do
        local playlist = stack[index]
        sheet.line(StrFormat('stack%d', index), {
          ui.listItem {
            name = 'open',
            label = nameOf(playlist),
            tone = index == 1 and 'positive' or nil,
            ---@return boolean
            onActivate = function()
              context.show(playlist)
              return true
            end,
          },
        })
      end
      sheet.close()
    end

    return {
      sheet.build {
        name = 'here',
        offset = bodyOffset,
        ---@param value number
        ---@return nil
        onScroll = function(value) bodyOffset = value end,
      },
    }
  end

  return here
end
