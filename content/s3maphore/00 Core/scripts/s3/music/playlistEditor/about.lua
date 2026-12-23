---@module 'doc.s3maphoreTypes'
---@omw-context player

---The "About" tab: what a playlist is called, what it is for and who made its music.

local Widgets = require 'scripts.s3.music.playlistEditor.widgets'
local addDetailFields = require 'scripts.s3.music.playlistEditor.detailFields'

local Fields = { 'title', 'description', 'artist', 'composer' }

---@param context S3maphorePlaylistEditorContext
---@return S3maphorePlaylistEditorPage
return function(context)
  local offset = 0
  local page = {}

  ---@return nil
  function page.reset() offset = 0 end

  ---@return boolean
  function page.cancel() return false end

  ---@param ui H3UI.Scope
  ---@param size openmw.util.Vector2
  ---@return openmw.ui.LayoutOrElement[]
  function page.build(ui, size)
    local sheet = Widgets.sheet(ui, size)
    addDetailFields(ui, sheet, {
      context = context,
      details = context.session.details.playlist,
      fields = Fields,
      needsTitle = true,
    })

    return {
      sheet.build {
        name = 'about',
        offset = offset,
        ---@param value number
        ---@return nil
        onScroll = function(value) offset = value end,
      },
    }
  end

  return page
end
