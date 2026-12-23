---@module 'doc.s3maphoreTypes'
---@omw-context player

---The page that takes a playlist someone shared, as text.

local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

---@param context S3maphorePlaylistEditorContext
---@param pasted fun() What to do once the playlist is open.
---@return S3maphorePlaylistEditorNewPage
return function(context, pasted)
  local text = ''
  ---@type string?
  local failure

  local page = {}

  ---@return nil
  function page.reset()
    text, failure = '', nil
  end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function page.build(ui, size)
    local field = Widgets.textField(ui, {
      name = 'shared',
      value = text,
      width = size.x,
      height = size.y - 2 * (Widgets.LineHeight + Widgets.Gap),
      multiline = true,
      problemWidth = 0,
      ---@param value string
      ---@return nil
      onChange = function(value) text = value end,
    })

    return {
      Widgets.line(ui, {
        name = 'actions',
        width = size.x,
        centered = true,
        children = {
          Widgets.action(ui, {
            name = 'open',
            label = Text 'PasteOpen',
            onActivate = function()
              failure = context.session.paste(text)
              if failure then
                context.rebuild()
              else
                pasted()
              end
            end,
          }),
          Widgets.action(ui, {
            name = 'cancel',
            label = Text 'Cancel',
            onActivate = context.leavePage,
          }),
        },
      }),
      field,
      Widgets.line(ui, {
        name = 'problem',
        width = size.x,
        centered = true,
        children = { ui.text { text = failure or '', tone = 'negative' } },
      }),
    }
  end

  return page
end
