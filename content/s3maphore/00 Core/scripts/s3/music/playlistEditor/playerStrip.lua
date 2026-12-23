---@module 'doc.s3maphoreTypes'
---@omw-context player

---The strip across the top of the window: what plays, and the buttons of a music player.

local openmwUi = require 'openmw.ui'
local util = require 'openmw.util'

local MusicManager = require 'scripts.s3.music.musicManager'
local MusicSettings = require 'scripts.s3.music.musicSettings'
local Player = require 'scripts.s3.music.player'
local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local TableInsert = table.insert

local UiAlignment, UtilVector2 = openmwUi.ALIGNMENT, util.vector2

local Padding = 6
-- Room for the four buttons, in letters of the text size.
local ButtonsWidth = 22

---What the two lines say: the song, or why there is none. What there is no room for is left out.
---@param fits fun(text: string): boolean
---@return string title
---@return string details
local function describe(fits)
  if not MusicSettings.MusicEnabled then return Text 'MusicIsOff', Text 'MusicIsOffHelp' end

  local track, playlistId = Player.current()
  if not track then
    local seconds = Player.quietFor()
    if seconds > 0 then return Text('QuietFor', { seconds = seconds }), Text 'QuietForHelp' end
    return Text 'NothingPlays', ''
  end

  local registry = MusicManager.playlistMetadata
  local song, metadata = registry.getTrackDisplayName(track), registry.getTrackMetadata(track)
  if metadata and metadata.artist then
    song = Text('SongBy', { artist = metadata.artist, song = song })
  end

  local playlist = playlistId and registry.getPlaylistDisplayName(playlistId)
  if Player.isListening() then
    if not playlist then return song, Text 'ListeningToSongs' end
    local details = Text('ListeningTo', { playlist = playlist })
    return song, fits(details) and details or Text('ListeningToShort', { playlist = playlist })
  end
  if not playlist then return song, '' end
  if metadata and metadata.album then
    local details = Text('SongFromAlbum', { album = metadata.album, playlist = playlist })
    if fits(details) then return song, details end
  end
  return song, Text('SongFrom', { playlist = playlist })
end

---@return S3maphorePlaylistEditorStrip
return function()
  -- What is on show, for telling whether anything changed.
  ---@type S3maphorePlaylistEditorStripState
  local shown = {}
  ---@type fun()?, fun()?
  local drawSong, drawButtons

  local strip = { Height = 2 * Widgets.LineHeight + 2 * Padding }

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement
  function strip.build(ui, size)
    local width = size.x - 2 * Padding - 2 * Widgets.Gap
    local buttonsWidth = ButtonsWidth * Widgets.textSize(ui)
    local textWidth = width - buttonsWidth

    ---@param scope H3UI.Scope
    ---@return openmw.ui.Layout[]
    local function songLines(scope)
      ---@param text string
      ---@return boolean
      local function fits(text) return Widgets.fits(scope, text, textWidth) end

      local title, details = describe(fits)
      return {
        Widgets.clipped(scope, title, textWidth),
        Widgets.clipped(scope, details, textWidth, 'muted'),
      }
    end

    ---@param scope H3UI.Scope
    ---@return openmw.ui.Layout[]
    local function buttons(scope)
      local enabled = MusicSettings.MusicEnabled
      local row = {
        Widgets.action(scope, {
          name = 'previous',
          label = Text 'PreviousSong',
          enabled = Player.hasPrevious(),
          onActivate = Player.previous,
        }),
        Widgets.action(scope, {
          name = 'next',
          label = Text 'NextSong',
          enabled = enabled,
          onActivate = function() MusicManager.requestSkip() end,
        }),
        Widgets.switch(scope, {
          name = 'music',
          label = Text 'SwitchMusic',
          value = enabled,
          ---@param value boolean
          ---@return nil
          onChange = function(value) MusicManager.overrideMusicEnabled(value) end,
        }),
      }
      -- In front, so that the others stay where they are.
      if Player.isListening() then
        TableInsert(
          row,
          1,
          Widgets.action(scope, {
            name = 'stop',
            label = Text 'StopListening',
            onActivate = Player.stop,
          })
        )
      end
      return row
    end

    -- Each half has an Element of its own, so that a countdown does not take the buttons from under
    -- the pointer.
    local songColumn, buttonRow
    local songElement, songUi = ui.isolate(
      ---@param scope H3UI.Scope
      ---@return openmw.ui.Layout
      function(scope)
        songColumn = scope.column {
          name = 'song',
          props = {
            autoSize = false,
            size = UtilVector2(textWidth, 2 * Widgets.LineHeight),
          },
          children = songLines(scope),
        }
        return songColumn
      end
    )
    local buttonsElement, buttonsUi = ui.isolate(
      ---@param scope H3UI.Scope
      ---@return openmw.ui.Layout
      function(scope)
        buttonRow = scope.row {
          name = 'buttons',
          props = {
            autoSize = false,
            size = UtilVector2(buttonsWidth, 2 * Widgets.LineHeight),
            align = UiAlignment.End,
            arrange = UiAlignment.Center,
          },
          gap = Widgets.Gap,
          children = buttons(scope),
        }
        return buttonRow
      end
    )

    function drawSong() songUi.setChildren(songColumn, songLines(songUi)) end
    function drawButtons() buttonsUi.setChildren(buttonRow, buttons(buttonsUi)) end

    return ui.box {
      name = 'player',
      padding = Padding,
      props = { size = size },
      children = {
        ui.row {
          name = 'halves',
          gap = Widgets.Gap,
          children = { songElement, buttonsElement },
        },
      },
    }
  end

  ---Show what changed since the last time.
  ---@return boolean moved Whether what plays changed, and not only how long it stays quiet.
  function strip.update()
    local track, playlistId = Player.current()
    local enabled, listening = MusicSettings.MusicEnabled, Player.isListening()
    local quiet, desired = Player.quietFor(), MusicManager.desiredPlaylist

    local moved = track ~= shown.track
      or playlistId ~= shown.playlistId
      or enabled ~= shown.enabled
      or listening ~= shown.listening
      or desired ~= shown.desired
      or (quiet > 0) ~= (shown.quiet ~= nil and shown.quiet > 0)
    if not moved and quiet == shown.quiet then return false end

    shown.track, shown.playlistId, shown.enabled = track, playlistId, enabled
    shown.listening, shown.quiet, shown.desired = listening, quiet, desired
    if drawSong then drawSong() end
    if moved and drawButtons then drawButtons() end
    return moved
  end

  ---Forget the strip that was on screen.
  ---@return nil
  function strip.close()
    drawSong, drawButtons = nil, nil
  end

  return strip
end
