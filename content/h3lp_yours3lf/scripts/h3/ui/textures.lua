---@omw-context menu|player

---The one place H3UI makes textures. The engine does not say what a texture was made from, so it is
---remembered here for whoever has to write a layout down.
---@module 'scripts.h3.ui.textures'

local I = require 'openmw.interfaces'
local ui = require 'openmw.ui'
local util = require 'openmw.util'

local SetMetatable = setmetatable

local UiTexture, UtilVector2 = ui.texture, util.vector2

local Zero = UtilVector2(0, 0)

---@type table<openmw.ui.TextureResource, H3UI.TextureRegion>
local Sources = SetMetatable({}, { __mode = 'k' })

---Make a texture, and remember what it was made from.
---@param options openmw.ui.TextureResourceOptions
---@return openmw.ui.TextureResource
local function create(options)
  local resource = UiTexture(options)
  Sources[resource] = {
    path = options.path,
    offset = options.offset or Zero,
    size = options.size or Zero,
  }

  return resource
end

---What a texture this script made was made from; nil for any other.
---@param resource openmw.ui.TextureResource
---@return H3UI.TextureRegion?
local function own(resource) return Sources[resource] end

---What a texture was made from. Each script has a copy of this module, and a layout built through
---`I.H3UI` holds textures that H3UI's own script made.
---@param resource openmw.ui.TextureResource
---@return H3UI.TextureRegion?
local function source(resource)
  return own(resource) or I.H3UI and I.H3UI.textureRegion(resource) or nil
end

return {
  create = create,
  own = own,
  source = source,
}
