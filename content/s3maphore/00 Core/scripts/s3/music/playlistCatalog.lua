---@module 'doc.s3maphoreTypes'
---@omw-context player
local Manager = require 'scripts.s3.music.musicManager'
local Reconciler = require 'scripts.s3.music.playlistReconciler'
local borrowsAlways = require 'scripts.s3.music.borrowsAlways'
local gameSelf = require 'openmw.self'
local kindOf = require 'scripts.s3.music.playlistKind'
local musicUtil = require 'scripts.s3.music.util'
local tierOf = require 'scripts.s3.music.playlistTier'
local playback = {
  rules = require('scripts.s3.music.playlistRules').rules,
  state = require 'scripts.s3.music.playlistState',
}
local ready, revision = false, 0
local decks = {
  Manager.explorePlaylists,
  Manager.battlePlaylists,
  Manager.specialPlaylists,
  Manager.stingerPlaylists,
}
local copy, equals = Reconciler.copy, Reconciler.equals

---@return nil
local function changed()
  revision = revision + 1
  if not ready then return end
  for i = 1, #decks do
    table.sort(decks[i], Manager.priorityThenRegistration)
  end
  gameSelf:sendEvent('S3maphoreCatalogChanged', {})
end

local catalog = Reconciler.new {
  playback = playback,
  prepare = function(p) musicUtil.initMissingPlaylistFields(p, Manager.INTERRUPT) end,
  register = function(p) Manager.registerPlaylist(p) end,
  remove = Manager.unregisterPlaylist,
  changed = changed,
  report = function(message) print('[ S3MAPHORE editor ]: ' .. message) end,
}
local finishLoading, view = catalog.finishLoading, catalog.view
---@diagnostic disable-next-line: duplicate-set-field
function catalog.finishLoading()
  finishLoading()
  ready = true
end

---Take note of a change to the playlists that was made elsewhere.
---@return nil
function catalog.touch() changed() end

function catalog.copy(value) return copy(value) end

function catalog.equals(a, b) return equals(a, b) end

---A number that is another one after every change to the playlists.
---@return integer
function catalog.revision() return revision end

catalog.category = tierOf
catalog.kind = kindOf

function catalog.categoryFor(id)
  local record = view(id)
  if not record then return end

  local transient = record.transientPlaylist
  local source = record.source and record.source.playlist
  local properties = record.entry and record.entry.properties
  local shown = transient or source or properties
  if type(shown) == 'table' and shown.trigger then return 'Stinger' end
  local priority = transient and transient.priority
    or source and source.priority
    or type(properties) == 'table' and properties.priority
  return type(priority) == 'number' and catalog.category(priority) or nil
end

---Where a playlist is listed. Edits to a playlist whose file is gone are 'Missing', and so is one
---that says no priority. A playlist made in the editor never had a file.
---@param id string
---@return 'Explore'|'Battle'|'Special'|'Stinger'|'Missing'|nil
function catalog.section(id)
  local record = view(id)
  if not record then return end

  local entry = record.entry
  local isUser = type(entry) == 'table' and entry.kind == 'user'
  if not record.source and not record.transientPlaylist and not isUser then return 'Missing' end
  return catalog.categoryFor(id) or 'Missing'
end

function catalog.canEdit(id)
  local record = view(id)
  return not catalog.documentDiagnostic()
    and record ~= nil
    and not record.transient
    and record.diagnostic == nil
    and (record.source ~= nil or record.entry ~= nil)
end

function catalog.canCreate(id) return not catalog.documentDiagnostic() and view(id) == nil end

---Every playlist by the section it is listed in, for reading only. Its status is what a message
---of the l10n file is named after.
---@return table<string, S3maphorePlaylistRow[]>
function catalog.sections()
  local result = { Explore = {}, Battle = {}, Special = {}, Stinger = {}, Missing = {} }
  local ids, readOnly = catalog.ids(), catalog.documentDiagnostic() ~= nil

  for i = 1, #ids do
    local id = ids[i]
    local record, section = view(id), catalog.section(id)
    ---@cast record -nil
    ---@cast section -nil
    local source, entry, transient = record.source, record.entry, record.transientPlaylist
    local playlist = transient or source and source.playlist
    local properties = type(entry) == 'table' and entry.properties
    local active = playlist and playlist.active
    if type(properties) == 'table' and type(properties.active) == 'boolean' then
      active = properties.active
    end
    local registered = Manager.registeredPlaylists[id]

    local rows = result[section]
    rows[#rows + 1] = {
      id = id,
      isNew = source == nil,
      status = readOnly and 'ReadOnly'
        or record.diagnostic and 'Unavailable'
        or section == 'Missing' and 'Missing'
        or record.transient and 'Added'
        or registered and not registered.silent and next(registered.tracks) == nil and not borrowsAlways(
          registered
        ) and 'NoMusic'
        or active == false and 'Off'
        or entry and source and 'Edited'
        or '',
    }
  end

  return result
end
return catalog
