---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_playlist_editor_session%.lua$' or '.'

package.path = table.concat({
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?/init.lua', root),
  StrFormat('%s/tests/?.lua', root),
  package.path,
}, ';')

package.loaded['openmw.core'] = { l10n = require('support.l10n').l10n }

local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Reconciler = require 'scripts.s3.music.playlistReconciler'
local newSession = require 'scripts.s3.music.playlistEditor.session'

local registered, refuse = {}, nil

---The catalog the game uses, without the music manager under it.
local function newCatalog()
  local catalog = Reconciler.new {
    playback = { state = {}, rules = {} },
    loadCode = function(code, environment)
      local chunk = assert(loadstring(code))
      setfenv(chunk, environment)
      return chunk
    end,
    prepare = function(playlist)
      playlist.interruptMode = playlist.interruptMode or 0
      if playlist.active == nil then playlist.active = true end
    end,
    register = function(playlist)
      if refuse then error(refuse, 0) end
      registered[playlist.id] = playlist
    end,
    remove = function(id) registered[id] = nil end,
  }
  catalog.copy, catalog.equals = Reconciler.copy, Reconciler.equals
  function catalog.category(priority)
    return priority <= 50 and 'Special' or priority <= 200 and 'Battle' or 'Explore'
  end
  function catalog.canEdit(id)
    local info = catalog.info(id)
    return not catalog.documentDiagnostic()
      and info ~= nil
      and not info.transient
      and info.diagnostic == nil
      and (info.source ~= nil or info.entry ~= nil)
  end
  function catalog.canCreate(id) return not catalog.documentDiagnostic() and catalog.info(id) == nil end
  return catalog
end

local function sourcePlaylist(id)
  return {
    id = id,
    priority = 900,
    tracks = { 'music/a.mp3' },
    isValidCallback = function() return false end,
  }
end

local catalog = newCatalog()
catalog.registerSource(sourcePlaylist 'mod/a', 'mod.lua')
local session = newSession(catalog)

-- A playlist from a file: edit, save, revert.
session.open 'mod/a'
assert(not session.dirty() and not session.canRevert(), 'an untouched playlist has edits')
assert(session.condition().kind == 'own', 'a callback is one rule that cannot be opened')
assert(not session.conditionDiffers(), 'an untouched playlist has other rules')
assert(select(2, session.export()):find 'own file', 'a callback cannot be shared')

-- Rules go around what the file decides, which still has its say.
session.setCondition(PlaylistConditions.not_(session.condition()))
assert(session.conditionDiffers() and session.save())
assert(registered['mod/a'].isValidCallback() == true, 'the playlist\'s own check was not asked')
session.restoreCondition()
assert(session.save() and catalog.entry 'mod/a' == nil, 'its own rules left an edit behind')

session.working.properties.active = false
assert(session.dirty() and session.canRevert(), 'a change was not noticed')
assert(session.save())
assert(not session.dirty() and registered['mod/a'].active == false, 'save did not apply')
assert(not session.revertDeletes(), 'a playlist file cannot be deleted from the editor')
session.working.properties.active = true
assert(session.save())
assert(catalog.entry 'mod/a' == nil, 'going back to the file\'s own values left an edit behind')
session.working.properties.randomize = true
assert(session.save() and session.canRevert())
assert(session.revert() == nil)
assert(catalog.entry 'mod/a' == nil and session.id == 'mod/a', 'revert closed the playlist')

-- Something typed that is not valid counts as unsaved work and stops the save.
session.setInvalid('priority', 'Enter a number.')
local saved, problem = session.save()
assert(session.dirty() and not saved and problem == 'Enter a number.', 'an invalid field was saved')
session.setInvalid('priority', nil)
assert(not session.dirty(), 'a corrected field still counts')

assert(session.lockedCategory() == 'Explore', 'a playlist file\'s edits may change its category')
assert(select(2, session.parseFadeOut '-1') and session.parseFadeOut '1.5' == 1.5)
assert(session.parseFadeOut '' == nil and select(2, session.parseFadeOut '') == nil)

-- A new playlist: names, saving, deleting.
assert(session.idProblem '' and session.idProblem 'Special' and session.idProblem 'mod/a')
assert(session.create('mod/a', 'Explore'), 'a name in use was accepted')
assert(session.id == 'mod/a', 'a refused name closed the open playlist')
assert(session.create('mine', 'Battle') == nil)
assert(session.dirty() and session.revertDeletes(), 'a new playlist is unsaved')
assert(session.working.properties.priority < 190, 'a new playlist loses to an installed one')
session.discard()
assert(session.id == nil and catalog.info 'mine' == nil, 'discarding kept a new playlist')

assert(session.create('mine', 'Explore') == nil)
session.setCondition(PlaylistConditions.state('isInCombat', 'eq', true))
assert(session.save() and registered.mine, 'a new playlist was not registered')
assert(session.lockedCategory() == nil, 'a playlist of the player\'s own may change category')
assert(session.export():find('isInCombat', 1, true), 'export')

-- A save the game refuses says why and loses nothing.
session.working.properties.randomize = true
refuse = 'no room'
saved, problem = session.save()
assert(not saved and problem == 'no room', 'the reason for a refused save')
assert(session.dirty() and session.working.properties.randomize, 'a refused save lost the edit')
refuse = nil
assert(session.save())

assert(session.revert() == nil)
assert(session.id == nil and registered.mine == nil, 'delete')

-- Catalog changes made elsewhere reach a clean playlist and leave unsaved work alone.
session.open 'mod/a'
session.working.properties.randomize = true
session.refresh()
assert(session.working.properties.randomize, 'a refresh threw away unsaved work')
session.discard()
catalog.removeSource 'mod/a'
session.refresh()
assert(session.id == nil, 'a playlist that is gone stayed open')

catalog.registerTransient(sourcePlaylist 'runtime')
session.open 'runtime'
assert(session.readOnly and not session.working, 'a runtime playlist was editable')

print 'S3maphore playlist editor session tests passed'
