---@module 'doc.s3maphoreTypes'
---@omw-context player

---A question over the whole screen. Nothing under it can be used until it is answered.

local Interfaces = require 'openmw.interfaces'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local UiContent, UiCreate, UiType, UtilVector2 = ui.content, ui.create, ui.TYPE, util.vector2

local Centre, FullSize = UtilVector2(0.5, 0.5), UtilVector2(1, 1)
local Shade = {
  resource = ui.texture { path = 'white' },
  color = util.color.rgb(0, 0, 0),
  alpha = 0.75,
  relativeSize = FullSize,
}

local Padding = 12

local Dialog = {}

---@type openmw.ui.Element?
local element
---@type H3UI.Scope?
local scope

---@return nil
function Dialog.close()
  if scope then scope.destroy() end
  if element then element:destroy() end
  element, scope = nil, nil
end

---@return boolean
function Dialog.isOpen() return element ~= nil end

---@param options S3maphorePlaylistEditorDialogOptions
---@return nil
function Dialog.open(options)
  Dialog.close()

  local dialogUi = Interfaces.H3UI.scope { element = function() return element end }
  scope = dialogUi

  local actions = {}
  for index = 1, #options.actions do
    local action = options.actions[index]
    actions[index] = Widgets.action(dialogUi, {
      name = action.name,
      label = action.label,
      tone = action.tone,
      onActivate = function()
        Dialog.close()
        if action.onActivate then action.onActivate() end
      end,
    })
  end

  local lines = {}
  for index = 1, #options.body do
    lines[index] = dialogUi.text { text = options.body[index] }
  end

  element = UiCreate {
    type = UiType.Widget,
    layer = 'Modal',
    name = 'S3maphore_PlaylistEditor_Dialog',
    props = { relativeSize = FullSize },
    content = UiContent {
      { type = UiType.Image, props = Shade },
      dialogUi.box {
        padding = Padding,
        props = { relativePosition = Centre, anchor = Centre },
        children = {
          dialogUi.column {
            gap = 2 * Widgets.Gap,
            children = {
              dialogUi.text { text = options.title, role = 'title' },
              dialogUi.column { gap = Widgets.Gap, children = lines },
              dialogUi.row { gap = Widgets.Gap, children = actions },
            },
          },
        },
      },
    },
  }

  dialogUi.surface { onCancel = Dialog.close }
end

return Dialog
