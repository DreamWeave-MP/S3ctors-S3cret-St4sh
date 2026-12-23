---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlist being edited: the working copy, what is saved, and what stops it being saved.
---Nothing here draws anything.

local AskedPlaces = require 'scripts.s3.music.askedPlaces'
local MetadataExport = require 'scripts.s3.music.metadataExport'
local MusicMarkers = require 'scripts.s3.music.musicMarkers'
local MusicSpots = require 'scripts.s3.music.musicSpots'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local PlaylistExport = require 'scripts.s3.music.playlistExport'
local PlaylistImport = require 'scripts.s3.music.playlistImport'
local SharedDetails = require 'scripts.s3.music.sharedDetails'
local SongbookWriter = require 'scripts.s3.music.songbook.writer'
local Text = require 'scripts.s3.music.text'

local MathHuge, Next, PCall, StrFormat, StrLower, TableInsert, ToNumber, ToString, Type =
  math.huge, next, pcall, string.format, string.lower, table.insert, tonumber, tostring, type

-- Ahead of every playlist that comes with S3maphore: whoever makes one wants to hear it.
local NewPriorities = { Explore = 300, Battle = 150, Special = 40, Stinger = 300 }

---@param message any
---@return string
local function plainMessage(message)
  return (ToString(message):gsub('^[^\n]-%.lua:%d+: ', ''):gsub('^%[string.-%]:%d+: ', ''))
end

---@param catalog S3maphorePlaylistCatalog
---@param registry S3maphoreMusicMetadataRegistry
---@return S3maphorePlaylistEditorSession
local function new(catalog, registry)
  local session = {}
  ---@type string?
  session.id = nil
  ---@type S3maphorePlaylistEditorWorking?
  session.working = nil
  ---@type S3maphorePlaylistEditorWorking?
  session.saved = nil
  ---@type string?
  session.readOnly = nil
  ---@type table<string, string>
  session.invalid = {}
  -- The spots that came with a playlist someone shared, until it is saved.
  ---@type S3maphoreMusicSpot[]
  local pending = {}

  ---What the playlist and its songs are called, and who made them.
  ---@type S3maphorePlaylistEditorDetails
  session.details = { playlist = {}, songs = {} }
  ---@type S3maphorePlaylistEditorDetails?
  local savedDetails

  ---@return nil
  local function forget()
    session.id, session.working, session.saved, session.readOnly = nil, nil, nil, nil
    session.invalid, pending = {}, {}
    session.details, savedDetails = { playlist = {}, songs = {} }, nil
  end

  ---Why a playlist cannot be edited.
  ---@param id string
  ---@return string
  local function whyReadOnly(id)
    local info = catalog.info(id)
    return catalog.documentDiagnostic()
      or info and info.diagnostic
      or Text(info and info.transient and 'ReadOnlyAdded' or 'ReadOnlyGone')
  end

  ---@param id string
  ---@return nil
  function session.open(id)
    forget()
    session.id = id
    session.details.playlist = registry.getDetails('playlists', id)
    savedDetails = catalog.copy(session.details)

    if catalog.canEdit(id) then
      session.working = catalog.draft(id)
      session.saved = catalog.copy(session.working)
      return
    end

    session.readOnly = whyReadOnly(id)
  end

  ---Why a new playlist cannot have this ID, or nil when it can.
  ---@param id string
  ---@return string?
  function session.idProblem(id)
    if id == '' then return Text 'ProblemNoName' end
    if id == 'Special' then return Text 'ProblemReservedName' end
    local diagnostic = catalog.documentDiagnostic()
    if diagnostic then return diagnostic end
    if not catalog.canCreate(id) then return Text 'ProblemNameTaken' end
  end

  ---@param id string
  ---@param category 'Explore'|'Battle'|'Special'|'Stinger'
  ---@param condition? S3maphoreConditionNode When it plays. Always, if left out.
  ---@param description? string
  ---@param trigger? string What sets it off, for a stinger.
  ---@return string? problem
  function session.create(id, category, condition, description, trigger)
    local problem = session.idProblem(id)
    if problem then return problem end

    forget()
    session.id = id
    session.details.playlist = { description = description, title = id }
    session.working = {
      kind = 'user',
      properties = { active = true, priority = NewPriorities[category], tracks = {} },
      condition = PlaylistConditions.serialize(condition or PlaylistConditions.all {}),
    }
    if trigger then
      local properties = session.working.properties
      properties.trigger, properties.stinger, properties.randomize =
        trigger, { mode = 'overlay' }, true
    end
  end

  ---The details of a song, to show and to edit. They belong to the song, whatever plays it.
  ---@param path string
  ---@return S3maphoreDetails
  function session.song(path)
    local songs = session.details.songs
    if not songs[path] then
      songs[path] = registry.getDetails('tracks', path)
      if savedDetails then savedDetails.songs[path] = catalog.copy(songs[path]) end
    end
    return songs[path]
  end

  ---Whether a song's details are not the ones it came with.
  ---@param path string
  ---@return boolean
  function session.songDiffers(path)
    return not catalog.equals(session.song(path), registry.getDetails('tracks', path, true))
  end

  ---@param path string
  ---@return nil
  function session.restoreSong(path)
    session.song(path)
    session.details.songs[path] = registry.getDetails('tracks', path, true)
  end

  ---@return boolean
  function session.dirty()
    if not session.working then return false end
    return Next(session.invalid) ~= nil
      or not session.saved
      or not catalog.equals(session.working, session.saved)
      or not catalog.equals(session.details, savedDetails)
  end

  ---@param id string
  ---@return nil
  local function saveDetails(id)
    registry.setDetails('playlists', id, session.details.playlist)
    for path, details in Next, session.details.songs do
      registry.setDetails('tracks', path, details)
    end
  end

  ---Record why a field cannot be saved as typed, or clear it with nil.
  ---@param field string
  ---@param problem? string
  ---@return nil
  function session.setInvalid(field, problem) session.invalid[field] = problem end

  ---Forget what was typed but not stored, for when its fields are drawn again.
  ---@return nil
  function session.clearInvalid() session.invalid = {} end

  ---@return string?
  function session.problem()
    local _, problem = Next(session.invalid)
    return problem
  end

  ---@param id string
  ---@param working S3maphorePlaylistEditorWorking
  ---@return nil
  local function store(id, working)
    local entry = catalog.delta(id, working)
    if entry then
      catalog.commit(id, entry)
    elseif catalog.entry(id) then
      catalog.delete(id)
    end
  end

  ---Add a song to another playlist, and save that one. The open playlist stays as it is.
  ---@param path string
  ---@param id string
  ---@return string? problem
  function session.copySong(path, id)
    local isOpen = id == session.id
    if not isOpen and not catalog.canEdit(id) then return whyReadOnly(id) end

    local target = isOpen and session.working or catalog.draft(id)
    local tracks = target.properties.tracks
    for index = 1, #tracks do
      if StrLower(tracks[index]) == StrLower(path) then
        local name = registry.getDetails('playlists', id).title or id
        return Text('ProblemSongThere', { playlist = name })
      end
    end

    TableInsert(tracks, path)
    local ok, failure = PCall(store, id, target)
    if not ok then return plainMessage(failure) end
  end

  ---Have a spot called what its playlist is, unless that has other rules too.
  ---@return nil
  local function nameSpot()
    local root, title = session.condition(), session.details.playlist.title
    local rule = root.kind == 'and' and #root.children == 1 and root.children[1] or root
    if title and rule.id == 'musicMarker' and #rule.args[1] == 1 then
      MusicSpots.rename(rule.args[1][1], title)
    end
  end

  ---@return boolean saved
  ---@return string? problem
  function session.save()
    local id, working = session.id, session.working
    if not id or not working then return false, Text 'ProblemNothingToSave' end

    local problem = session.problem()
    if problem then return false, problem end
    if not session.dirty() then return true end

    for index = 1, #pending do
      MusicSpots.add(pending[index])
    end
    local ok, failure = PCall(function()
      if not session.saved or not catalog.equals(working, session.saved) then store(id, working) end
      saveDetails(id)
    end)
    if not ok then
      for index = 1, #pending do
        MusicSpots.remove(pending[index].id)
      end
      return false, plainMessage(failure)
    end
    nameSpot()

    session.open(id)
    return true
  end

  ---Whether there is anything saved or unsaved to throw away.
  ---@return boolean
  function session.canRevert()
    if not session.id or catalog.documentDiagnostic() then return false end
    return session.dirty()
      or catalog.entry(session.id) ~= nil
      or registry.isEdited('playlists', session.id)
  end

  ---Whether reverting leaves no playlist, because nothing but the editor defines it.
  ---@return boolean
  function session.revertDeletes() return session.id ~= nil and catalog.source(session.id) == nil end

  ---Throw away the working copy and every saved edit.
  ---@return string? problem
  function session.revert()
    local id = session.id
    if not id or not session.canRevert() then return end

    if catalog.entry(id) then
      local ok, failure = PCall(catalog.delete, id)
      if not ok then return plainMessage(failure) end
    end
    registry.setDetails('playlists', id, registry.getDetails('playlists', id, true))

    if catalog.info(id) then
      session.open(id)
    else
      forget()
    end
  end

  ---Throw away what is not saved.
  ---@return nil
  function session.discard()
    local id = session.id
    if id and catalog.info(id) then
      session.open(id)
    else
      forget()
    end
  end

  ---Take in a change to the catalog made elsewhere. Unsaved work is left as it is.
  ---@return nil
  function session.refresh()
    if session.id and not session.dirty() then session.discard() end
  end

  ---What the playlist file itself says about when it plays.
  ---@return S3maphoreStoredCondition?
  local function sourceCondition()
    local source = session.id and catalog.source(session.id)
    return source and source.condition or nil
  end

  ---Whether when it plays is not what its playlist file says.
  ---@return boolean
  function session.conditionDiffers()
    local original = sourceCondition()
    return original ~= nil and not catalog.equals(original, session.working.condition)
  end

  ---Go back to what the playlist file says.
  ---@return nil
  function session.restoreCondition() session.working.condition = sourceCondition() end

  ---The category a playlist file's edits must stay in, or nil when any will do.
  ---@return string?
  function session.lockedCategory()
    local source = session.id and catalog.source(session.id)
    return source and catalog.category(source.playlist.priority) or nil
  end

  ---When the playlist being edited plays, as a tree.
  ---@return S3maphoreConditionNode
  function session.condition() return PlaylistConditions.deserialize(session.working.condition) end

  ---@param root S3maphoreConditionNode
  ---@return nil
  function session.setCondition(root) session.working.condition = PlaylistConditions.serialize(root) end

  ---What the player wrote about the songs of the playlist.
  ---@return table<string, S3maphoreDetails> songs By track path.
  local function editedSongs()
    local songs = {}
    local tracks = session.working.properties.tracks
    for index = 1, #tracks do
      local path = tracks[index]
      if session.songDiffers(path) then
        songs[path] = catalog.copy(session.song(path))
        songs[path].title = songs[path].title or registry.getTrackDisplayName(path)
      end
    end
    return songs
  end

  ---The spots the open playlist asks for, which have to come along with it.
  ---@return S3maphoreMusicSpot[]
  local function askedSpots()
    local spots, isKnown = {}, {}
    AskedPlaces.each(session.condition(), function(place)
      local spot = MusicSpots.get(place)
      for index = 1, #pending do
        if pending[index].id == place then spot = pending[index] end
      end
      if spot and not isKnown[place] then
        isKnown[place] = true
        spots[#spots + 1] = spot
      end
    end)
    return spots
  end

  ---The open playlist as one text, for someone else to paste or keep as a playlist file.
  ---@param isSongbook? boolean As the text of a book in a plugin.
  ---@return string? text
  ---@return string? problem
  function session.export(isSongbook)
    local problem = session.problem()
    if problem then return nil, problem end
    if PlaylistConditions.usesOwn(session.condition()) then return nil, Text 'ProblemShareOwn' end

    local id, details, songs = session.id, session.details.playlist, editedSongs()
    ---@cast id -nil
    local spots, source = askedSpots(), catalog.source(id)
    if isSongbook then
      if #spots > 0 then return nil, Text 'ProblemShareSpot' end
      local ok, book = PCall(SongbookWriter, id, session.working, source, details, songs)
      if not ok then return nil, plainMessage(book) end
      return book
    end
    local ok, result = PCall(PlaylistExport, id, session.working, source, spots)
    if not ok then return nil, plainMessage(result) end
    return SharedDetails.add(result, MetadataExport(id, details, songs))
  end

  ---An ID like this one that no playlist has yet.
  ---@param id string
  ---@return string free
  ---@return integer? number What was added to it.
  local function freeId(id)
    if catalog.canCreate(id) then return id end
    local number = 2
    while not catalog.canCreate(StrFormat('%s %d', id, number)) do
      number = number + 1
    end
    return StrFormat('%s %d', id, number), number
  end

  ---The spots someone's playlist came with that are not here yet. One with the ID of another place gets
  ---an ID of its own.
  ---@param working S3maphorePlaylistEditorWorking Is changed to ask for the new IDs.
  ---@param values any
  ---@return S3maphoreMusicSpot[]
  local function takeSpots(working, values)
    local spots, places = {}, MusicMarkers.all().places
    local root = PlaylistConditions.deserialize(working.condition)
    for index = 1, Type(values) == 'table' and #values or 0 do
      local spot = MusicSpots.read(values[index])
      local known = MusicSpots.get(spot.id)
      if not known or not MusicSpots.isSame(known, spot) then
        if known or places[spot.id] then
          local id = MusicSpots.freeId(spot.id)
          AskedPlaces.rename(root, spot.id, id)
          spot.id = id
        end
        spots[#spots + 1] = spot
      end
    end
    working.condition = PlaylistConditions.serialize(root)
    return spots
  end

  ---Open a playlist someone shared, to be saved. One that is installed here too gets the changes they
  ---made to it, and any other is a new playlist.
  ---@param text string
  ---@return string? problem
  function session.paste(text)
    local diagnostic = catalog.documentDiagnostic()
    if diagnostic then return diagnostic end

    local playlist, given = PlaylistImport(text)
    if not playlist or playlist.id == '' or playlist.id == 'Special' then
      return Text 'ProblemPaste'
    end
    local adopted, working = PCall(catalog.adopt, playlist)
    if not adopted then return Text 'ProblemPaste' end
    if PlaylistConditions.usesOwn(PlaylistConditions.deserialize(working.condition)) then
      return Text 'ProblemPasteOwn'
    end
    local taken, spots = PCall(takeSpots, working, playlist.spots)
    if not taken then return Text 'ProblemPaste' end

    local shared = given and Type(given.playlists) == 'table' and given.playlists[playlist.id]
    local details = registry.readDetails(shared)
    local source = catalog.source(playlist.id)
    if
      source
      and catalog.canEdit(playlist.id)
      and catalog.kind(source.playlist) == catalog.kind(working.properties)
    then
      session.open(playlist.id)
      session.working.properties, session.working.condition = working.properties, working.condition
      if shared then session.details.playlist = details end
    else
      local id, number = freeId(playlist.id)
      forget()
      session.id, session.working, session.details.playlist = id, working, details
      details.title = details.title or playlist.id
      if number then details.title = StrFormat('%s %d', details.title, number) end
    end

    pending = spots

    -- What the player wrote about a song themselves stays.
    local songs = {}
    for path, song in Next, given and Type(given.tracks) == 'table' and given.tracks or {} do
      songs[StrLower(path)] = song
    end
    local tracks = session.working.properties.tracks
    for index = 1, #tracks do
      local path = tracks[index]
      local song = songs[StrLower(path)]
      if song and not registry.isEdited('tracks', path) then
        session.song(path)
        session.details.songs[path] = registry.readDetails(song)
      end
    end
  end

  ---@param text string
  ---@return number? seconds Nil without a problem leaves it to the setting.
  ---@return string? problem
  function session.parseSeconds(text)
    if text == '' then return end

    local seconds = ToNumber(text)
    if not seconds or seconds ~= seconds or seconds == MathHuge then
      return nil, Text 'ProblemSeconds'
    end
    if seconds < 0 then return nil, Text 'ProblemNegative' end
    return seconds
  end

  return session
end

return new
