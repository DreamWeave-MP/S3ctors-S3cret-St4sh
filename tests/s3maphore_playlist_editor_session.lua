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

local decodeYaml = require('support.yaml').decode

---@param code string
---@param environment table
---@return function
local function loadCode(code, environment)
  local chunk = assert(loadstring(code))
  setfenv(chunk, environment)
  return chunk
end

package.loaded['openmw.core'] = { l10n = require('support.l10n').l10n }
package.loaded['openmw.self'] = {}
package.loaded['openmw.types'] = require 'support.recordStores'()
package.loaded['openmw.util'] = { loadCode = loadCode }
package.loaded['openmw.markup'] = {
  decodeYaml = decodeYaml,
  loadYaml = function()
    return {
      playlists = { ['mod/a'] = { artist = 'Someone', title = 'A' } },
      tracks = { ['a.mp3'] = { artist = 'Someone', title = 'Song', year = 2002 } },
    }
  end,
}
package.loaded['scripts.s3.music.playlistState'] = {}
package.loaded['scripts.s3.music.util'] = {
  debugLog = function() end,
  makeReadOnly = function(value) return value end,
  trackPath = function(path) return path:find '^music/' and path or 'music/' .. path end,
}

local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local Reconciler = require 'scripts.s3.music.playlistReconciler'
local newSession = require 'scripts.s3.music.playlistEditor.session'

local registered, refuse = {}, nil

---The catalog the game uses, without the music manager under it.
local function newCatalog()
  local catalog = Reconciler.new {
    playback = { state = {}, rules = {} },
    loadCode = loadCode,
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
  catalog.kind = require 'scripts.s3.music.playlistKind'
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
package.loaded['scripts.s3.normalizePath'] = string.lower
package.loaded['openmw.self'] = { sendEvent = function() end }
local Registry = require 'scripts.s3.music.musicMetadata'
local session = newSession(catalog, Registry)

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
assert(select(2, session.parseSeconds '-1') and session.parseSeconds '1.5' == 1.5)
assert(session.parseSeconds '' == nil and select(2, session.parseSeconds '') == nil)

-- Names and credits: a playlist's own, and those of its songs.
Registry.loadYamlFile 'playlists/a.yaml'
session.open 'mod/a'
assert(session.details.playlist.title == 'A' and not session.dirty(), 'details are there to edit')
session.details.playlist.artist = nil
session.details.playlist.description = 'For "a"\nand b'
session.song('music/a.mp3').title = 'Another'
assert(session.dirty() and session.songDiffers 'music/a.mp3', 'details count as edits')
registered['mod/a'] = nil
assert(session.save())
assert(registered['mod/a'] == nil, 'a new name does not register the playlist again')
assert(Registry.getPlaylistMetadata('mod/a').artist == nil, 'a cleared field stays cleared')
assert(Registry.getTrackDisplayName 'music/a.mp3' == 'Another')
assert(Registry.getTrackMetadata('music/a.mp3').year == 2002, 'what was not edited is as it was')

session.setCondition(PlaylistConditions.all {})
local yaml = session.export()
session.restoreCondition()
assert(yaml:find('description: "For \\"a\\"\\nand b"', 1, true), 'text is quoted')
assert(
  yaml:find('"music/a.mp3":\n    title: "Another"\n    artist: "Someone"\n    year: 2002', 1, true)
)

-- They are kept by the saved game, and nothing else in it is.
local kept = Registry.save()
kept = Reconciler.copy(kept)
kept.tracks['music/b.mp3'] = { nonsense = 'x', title = 5 }
session.restoreSong 'music/a.mp3'
assert(session.save() and not Registry.isEdited('tracks', 'music/a.mp3'), 'a song goes back')
assert(session.canRevert() and session.revert() == nil)
assert(session.details.playlist.artist == 'Someone', 'and so does the playlist')
Registry.load(kept)
assert(Registry.getTrackDisplayName 'music/a.mp3' == 'Another')
assert(Registry.getTrackMetadata 'music/b.mp3' == nil)
session.open 'mod/a'
session.revert()

-- Silence and borrowing can be taken out of what a file says, and put back.
local quiet = sourcePlaylist 'mod/quiet'
quiet.silenceBetweenTracks = { min = 1, max = 2 }
quiet.fallback = { playlists = { 'mod/a' }, playlistChance = 0.2 }
catalog.registerSource(quiet, 'mod.lua')
session.open 'mod/quiet'
session.working.properties.silenceBetweenTracks = nil
session.working.properties.fallback.playlists[2] = 'mod/b'
assert(session.save())
assert(registered['mod/quiet'].silenceBetweenTracks == nil, 'silence was not cleared')
assert(#registered['mod/quiet'].fallback.playlists == 2)
session.setCondition(PlaylistConditions.all {})
assert(not session.export():find('silenceBetweenTracks', 1, true), 'Share has what was cleared')
session.working.properties.silenceBetweenTracks = { min = 5, max = 1 }
assert(not session.save(), 'a range the wrong way round was saved')
session.revert()
assert(registered['mod/quiet'].silenceBetweenTracks.max == 2)
session.open 'mod/a'

-- A new playlist: names, saving, deleting.
assert(session.idProblem '' and session.idProblem 'Special' and session.idProblem 'mod/a')
assert(session.create('mod/a', 'Explore'), 'a name in use was accepted')
assert(session.id == 'mod/a', 'a refused name closed the open playlist')
assert(session.create('mine', 'Battle') == nil)
assert(session.dirty() and session.revertDeletes(), 'a new playlist is unsaved')
assert(session.working.properties.priority < 190, 'a new playlist loses to an installed one')
session.discard()
assert(session.id == nil and catalog.info 'mine' == nil, 'discarding kept a new playlist')

assert(session.create('mine', 'Explore', nil, 'For me') == nil)
assert(
  session.details.playlist.description == 'For me' and session.details.playlist.title == 'mine'
)
session.setCondition(PlaylistConditions.state('isInCombat', 'eq', true))
assert(session.save() and registered.mine, 'a new playlist was not registered')
assert(session.lockedCategory() == nil, 'a playlist of the player\'s own may change category')
assert(session.export():find('isInCombat', 1, true), 'export')

-- What was shared opens as the same playlist for someone who does not have it.
session.working.properties.tracks = { 'music/A.mp3', 'music/odd #1 ]==].mp3' }
session.details.playlist.title = 'Mine ]==] #1'
session.song('music/odd #1 ]==].mp3').artist = 'Someone "else"'
assert(session.save())
local shared = session.export()
assert(shared, 'the playlist can be shared')
assert(not shared:find '#', 'a text field would take that for a color')
local songbook = session.export(true)
assert(songbook and not songbook:find '#', 'nor in a songbook')
assert(songbook:find('Name: mine\nTitle: "Mine ]==] &num;1"', 1, true), songbook)
assert(songbook:find('When:\n  In combat: yes\nSongs:\n  - music/A.mp3', 1, true), songbook)
assert(songbook:find('\n    Artist: "Someone &quot;else&quot;"', 1, true), songbook)
local savedMine = catalog.entry 'mine'
session.revert()
Registry.setDetails('tracks', 'music/odd #1 ]==].mp3', {})
assert(session.paste(shared) == nil, 'and pasted')
assert(session.id == 'mine' and session.dirty(), 'it is open, and not saved')
assert(catalog.equals(session.working, savedMine), 'it is the same playlist')
assert(session.details.playlist.title == 'Mine ]==] #1', 'its name came along')
assert(session.details.playlist.description == 'For me')
assert(session.song('music/odd #1 ]==].mp3').artist == 'Someone "else"', 'so did its credits')
assert(session.save() and registered.mine)

-- Another one of that name is not replaced.
assert(session.paste((shared:gsub('\n', '\r\n'))) == nil, 'other line endings are fine')
assert(session.id == 'mine 2' and session.details.playlist.title == 'Mine ]==] #1 2')
session.discard()

-- Changes to an installed playlist are changes to it here too.
session.open 'mod/a'
session.working.properties.randomize = true
session.setCondition(PlaylistConditions.state('isInCombat', 'eq', true))
local changes = session.export()
session.discard()
assert(session.paste(changes) == nil)
assert(session.id == 'mod/a' and session.working.kind == 'override' and session.dirty())
assert(session.working.properties.randomize and session.condition().id == 'isInCombat')
session.discard()
assert(not session.dirty(), 'nothing counts until it is saved')

-- Anything else is turned down, and gets nowhere near the game.
for _, text in ipairs {
  '',
  'hello',
  'return 5',
  'return {}',
  'return { { id = "x" } }',
  'return { { id = "Special", priority = 700, tracks = {}, condition = When.all {} } }',
  'return { { id = "x", priority = 700, tracks = { 5 }, condition = When.all {} } }',
  'local reached = require "openmw.self" return { { id = "x", priority = 700, tracks = {} } }',
} do
  assert(session.paste(text), text)
  assert(session.id == 'mod/a', 'the open playlist stays open')
end
local own = 'return { { id = "x", priority = 700, tracks = {}, isValidCallback = math.huge } }'
assert(session.paste(own))
own = own:gsub('math.huge', 'function() end')
assert(session.paste(own):find '%.lua', 'code goes in a file')
session.open 'mine'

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
assert(not Registry.isEdited('playlists', 'mine'), 'its name was left behind')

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
