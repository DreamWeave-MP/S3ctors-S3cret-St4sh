---@module 'doc.s3maphoreTypes'
---@omw-context player
local AskedPlaces = require 'scripts.s3.music.askedPlaces'
local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local kindOf = require 'scripts.s3.music.playlistKind'
local PlaylistReconciler = {}

local function copy(value, seen)
  if type(value) ~= 'table' then return value end
  seen = seen or {}
  if seen[value] then return seen[value] end
  local out = {}
  seen[value] = out
  for k, v in pairs(value) do
    out[k] = copy(v, seen)
  end
  return out
end

PlaylistReconciler.copy = copy
PlaylistReconciler.properties = {
  'active',
  'priority',
  'randomize',
  'cycleTracks',
  'playOneTrack',
  'silent',
  'interruptMode',
  'fadeOut',
  'silenceBetweenTracks',
  'fallback',
  'tracks',
  'trigger',
  'stinger',
}

local propertySet = {}
for i = 1, #PlaylistReconciler.properties do
  propertySet[PlaylistReconciler.properties[i]] = true
end

-- What a playlist file may set, and an edit may leave out again. False stands for that.
local Clearable = { 'fadeOut', 'silenceBetweenTracks', 'fallback' }

local function finite(n) return type(n) == 'number' and n == n and math.abs(n) ~= math.huge end

local function equal(a, b, seen)
  if type(a) ~= type(b) then return false end
  if type(a) ~= 'table' then return a == b end
  seen = seen or {}
  if seen[a] == b then return true end
  seen[a] = b
  for k, v in pairs(a) do
    if not equal(v, b[k], seen) then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

PlaylistReconciler.equals = equal

local function validateSilence(silence)
  assert(type(silence) == 'table', 'Silence must be a table')
  local least, most, chance = silence.min or 0, silence.max or 30, silence.chance or 1
  assert(finite(least) and finite(most) and least >= 0 and most >= least, 'Invalid silence range')
  assert(finite(chance) and chance >= 0 and chance <= 1, 'Silence chance must be from 0 to 1')
end

local function validateFallback(fallback)
  assert(type(fallback) == 'table', 'Fallback must be a table')
  local chance = fallback.playlistChance or 0.5
  assert(finite(chance) and chance >= 0 and chance <= 1, 'Fallback chance must be from 0 to 1')
  for _, key in ipairs { 'playlists', 'tracks' } do
    assert(fallback[key] == nil or type(fallback[key]) == 'table', 'Fallback must list ' .. key)
    for _, value in ipairs(fallback[key] or {}) do
      assert(type(value) == 'string' and value ~= '', 'Invalid name in fallback ' .. key)
    end
  end
end

local function validateProperties(p)
  assert(type(p) == 'table', 'Playlist properties must be a table')
  for k, v in pairs(p) do
    assert(propertySet[k], 'Unknown editable property: ' .. tostring(k))
    if k == 'tracks' then
      assert(type(v) == 'table', 'Tracks must be an array')
      local count = 0
      for index, path in pairs(v) do
        count = count + 1
        assert(type(index) == 'number' and index >= 1 and index % 1 == 0, 'Invalid track index')
        assert(type(path) == 'string' and path ~= '' and #path <= 16384, 'Invalid track path')
      end
      assert(count <= 10000, 'Too many tracks')
      for i = 1, count do
        assert(v[i] ~= nil, 'Sparse track array')
      end
    elseif k == 'priority' then
      assert((finite(v) and v <= 1000) or v == math.huge, 'Priority must be <= 1000, or Never')
    elseif k == 'fadeOut' then
      -- False leaves out what the playlist file sets.
      assert(v == false or finite(v) and v >= 0, 'Fade out must be finite and nonnegative')
    elseif k == 'silenceBetweenTracks' then
      if v ~= false then validateSilence(v) end
    elseif k == 'fallback' then
      if v ~= false then validateFallback(v) end
    elseif k == 'interruptMode' then
      assert(v == 0 or v == 1 or v == 2 or v == 3, 'Invalid interrupt mode')
    elseif k == 'trigger' then
      assert(type(v) == 'string' and v ~= '', 'Trigger must be a name')
    elseif k == 'stinger' then
      -- An edit of nothing else leaves the trigger to the playlist file.
      assert(type(v) == 'table', 'Stinger must be a table')
    else
      assert(type(v) == 'boolean', k .. ' must be boolean')
    end
  end
end

local function validateEntry(id, entry)
  assert(type(id) == 'string' and id ~= '' and id ~= 'Special', 'Invalid or reserved playlist ID')
  assert(type(entry) == 'table', 'Editor entry must be a table')
  for k in pairs(entry) do
    assert(
      k == 'kind' or k == 'source' or k == 'properties' or k == 'condition',
      'Unknown editor entry field: ' .. tostring(k)
    )
  end
  assert(entry.kind == 'user' or entry.kind == 'override', 'Unknown playlist ownership kind')
  if entry.kind == 'override' then
    assert(
      type(entry.source) == 'string' and entry.source ~= '',
      'Override requires source provenance'
    )
  else
    assert(entry.source == nil, 'User playlist cannot have external source')
  end
  validateProperties(entry.properties)
  local condition = entry.condition ~= nil and PlaylistConditions.deserialize(entry.condition)
  if entry.kind == 'user' then
    assert(condition, 'User playlist requires a condition')
    assert(
      not PlaylistConditions.usesOwn(condition),
      'User playlist has no playlist file to take a condition from'
    )
    assert(
      entry.properties.priority ~= nil and entry.properties.tracks ~= nil,
      'User playlist requires priority and tracks'
    )
  end
end

PlaylistReconciler.validateEntry = validateEntry

-- What a playlist file with a callback of its own is taken to say.
local OwnCondition = PlaylistConditions.serialize(PlaylistConditions.own())

function PlaylistReconciler.new(adapter)
  local sources, entries, diagnostics, transients = {}, {}, {}, {}
  local rejectedDocument
  local reconciler = {}

  local function diagnose(id, message)
    diagnostics[id] = tostring(message)
    if adapter.report then adapter.report(tostring(id) .. ': ' .. tostring(message)) end
  end

  local function materialize(id, entry)
    validateEntry(id, entry)
    local source = sources[id]
    if entry.kind == 'override' then
      assert(source, 'Source missing; saved edits retained but inactive')
      assert(source.owner == entry.source, 'Source conflict; saved edits retained but inactive')
    else
      assert(not source, 'User playlist ID conflicts with a source playlist')
    end
    local playlist = source and copy(source.playlist) or { id = id }
    for k, v in pairs(entry.properties) do
      playlist[k] = copy(v)
    end
    for i = 1, #Clearable do
      if playlist[Clearable[i]] == false then playlist[Clearable[i]] = nil end
    end
    if source then
      assert(
        kindOf(playlist) == kindOf(source.playlist),
        'Changing playlist category is not supported'
      )
    end
    if entry.condition then
      local root = PlaylistConditions.deserialize(entry.condition)
      playlist.atMarker = AskedPlaces.onlyAtMarkers(root, playlist.atMarker)
      playlist.isValidCallback = PlaylistConditions.compile(
        root,
        adapter.playback,
        adapter.loadCode,
        source and source.playlist.isValidCallback
      )
    end
    if adapter.prepare then adapter.prepare(playlist) end
    assert(type(playlist.isValidCallback) == 'function', 'Effective playlist requires callback')
    return playlist
  end

  local function publish(playlist)
    adapter.register(playlist)
    if adapter.changed then adapter.changed() end
  end

  local function unpublish(id)
    if adapter.remove then adapter.remove(id) end
    if adapter.changed then adapter.changed() end
  end

  function reconciler.reconcile(id)
    diagnostics[id] = nil
    local source, entry = sources[id], entries[id]
    local transient = transients[id]

    if entry then
      local ok, playlist = pcall(materialize, id, entry)
      if not ok then
        diagnose(id, playlist)
      elseif not transient then
        publish(playlist)
        return
      end
    end

    if transient then return end

    if source then
      publish(copy(source.playlist))
    else
      unpublish(id)
    end
  end

  ---Turn the condition a playlist declares into the callback that playback asks.
  ---@return S3maphoreStoredCondition condition What the editor shows for it.
  local function adoptCondition(playlist)
    if playlist.trigger ~= nil and playlist.isValidCallback == nil then
      playlist.condition = playlist.condition or PlaylistConditions.all {}
    end
    if playlist.condition == nil then return OwnCondition end
    assert(
      playlist.isValidCallback == nil,
      'A playlist can have a condition or an isValidCallback, but not both'
    )
    local root = PlaylistConditions.validate(playlist.condition)
    assert(not PlaylistConditions.usesOwn(root), 'A condition cannot refer to itself')
    playlist.isValidCallback = PlaylistConditions.compile(root, adapter.playback, adapter.loadCode)
    playlist.atMarker = AskedPlaces.onlyAtMarkers(root)
    playlist.condition = nil
    return PlaylistConditions.serialize(root)
  end

  ---What a playlist file says, as a playlist of the player's own.
  ---@param playlist S3maphorePlaylist
  ---@return S3maphorePlaylistEditorWorking
  function reconciler.adopt(playlist)
    local source = copy(playlist)
    local condition = adoptCondition(source)
    if adapter.prepare then adapter.prepare(source) end
    local working = { kind = 'user', properties = {}, condition = condition }
    for i = 1, #PlaylistReconciler.properties do
      local key = PlaylistReconciler.properties[i]
      working.properties[key] = source[key]
    end
    validateProperties(working.properties)
    return working
  end

  function reconciler.registerSource(playlist, owner)
    assert(type(owner) == 'string' and owner ~= '', 'Source owner required')
    assert(playlist.id ~= 'Special', 'Special is reserved for runtime playback')
    local source = copy(playlist)
    local condition = adoptCondition(source)
    if adapter.prepare then adapter.prepare(source) end
    local previous = sources[source.id]
    sources[source.id] = { condition = condition, owner = owner, playlist = source }
    local ok, failure = pcall(reconciler.reconcile, source.id)
    if not ok then
      sources[source.id] = previous
      error(failure, 0)
    end
  end

  function reconciler.removeSource(id)
    sources[id] = nil
    reconciler.reconcile(id)
  end

  function reconciler.registerTransient(playlist)
    local transient = copy(playlist)
    adoptCondition(transient)
    transients[playlist.id] = transient
    publish(copy(transient))
  end

  function reconciler.load(document)
    entries, diagnostics, rejectedDocument = {}, {}, nil
    if document == nil then return end
    if type(document) ~= 'table' or document.version ~= 1 or type(document.entries) ~= 'table' then
      rejectedDocument = document
      diagnose('$document', 'Unsupported or malformed editor document; editing disabled')
      return
    end
    for k in pairs(document) do
      if k ~= 'version' and k ~= 'entries' then
        rejectedDocument = document
        diagnose('$document', 'Unexpected editor document field; editing disabled')
        return
      end
    end
    entries = copy(document.entries)
    for id, entry in pairs(entries) do
      local ok, err = pcall(validateEntry, id, entry)
      if not ok then diagnose(id, err) end
    end
  end

  function reconciler.finishLoading()
    local ids = {}
    for id in pairs(entries) do
      -- Registering a source already reconciled its entry.
      if type(id) == 'string' and not sources[id] then ids[#ids + 1] = id end
    end
    table.sort(ids)
    for i = 1, #ids do
      reconciler.reconcile(ids[i])
    end
  end

  function reconciler.save()
    if rejectedDocument ~= nil then return copy(rejectedDocument) end
    return { version = 1, entries = copy(entries) }
  end

  function reconciler.commit(id, entry)
    assert(rejectedDocument == nil, 'Cannot edit an unsupported editor document')
    validateEntry(id, entry)
    local previous = entries[id]
    local previousPriority = previous
        and previous.kind == 'user'
        and previous.properties
        and previous.properties.priority
      or nil
    local nextPriority = entry.kind == 'user' and entry.properties.priority or nil
    local categoryChanged = previousPriority
      and nextPriority
      and kindOf(previous.properties) ~= kindOf(entry.properties)
    local playlist = materialize(id, entry)
    local previousEntry, previousDiagnostic = entries[id], diagnostics[id]
    local previousPlaylist
    if categoryChanged and not transients[id] then
      previousPlaylist = previousEntry and materialize(id, previousEntry)
        or sources[id] and copy(sources[id].playlist)
    end
    if categoryChanged and adapter.remove and not transients[id] then adapter.remove(id) end
    entries[id], diagnostics[id] = copy(entry), nil
    local ok, failure = pcall(function()
      if not transients[id] then publish(playlist) end
    end)
    if not ok then
      entries[id], diagnostics[id] = previousEntry, previousDiagnostic
      if previousPlaylist then
        local restored, restoreFailure = pcall(publish, previousPlaylist)
        if not restored then error(restoreFailure, 0) end
      end
      error(failure, 0)
    end
  end

  function reconciler.delete(id)
    assert(rejectedDocument == nil, 'Cannot edit an unsupported editor document')
    local previousEntry, previousDiagnostic = entries[id], diagnostics[id]
    entries[id], diagnostics[id] = nil, nil
    local ok, failure = pcall(function()
      if transients[id] then
        return
      elseif sources[id] then
        publish(copy(sources[id].playlist))
      else
        unpublish(id)
      end
    end)
    if not ok then
      entries[id], diagnostics[id] = previousEntry, previousDiagnostic
      error(failure, 0)
    end
  end

  function reconciler.draft(id)
    assert(rejectedDocument == nil, 'Cannot edit an unsupported editor document')
    assert(not diagnostics[id], diagnostics[id])
    local source, entry = sources[id], entries[id]
    assert(source or entry, 'Runtime-only playlist has no persistent source identity')
    local effective = entry and materialize(id, entry) or copy(source.playlist)
    local properties = {}
    for i = 1, #PlaylistReconciler.properties do
      local key = PlaylistReconciler.properties[i]
      properties[key] = copy(effective[key])
    end
    return {
      kind = source and 'override' or 'user',
      source = source and source.owner,
      properties = properties,
      condition = copy(entry and entry.condition or source and source.condition),
    }
  end

  function reconciler.delta(id, draft)
    local result = copy(draft)
    local source = sources[id]
    if source then
      for k, v in pairs(result.properties) do
        if equal(v, source.playlist[k]) then result.properties[k] = nil end
      end
      for i = 1, #Clearable do
        local key = Clearable[i]
        if draft.properties[key] == nil and source.playlist[key] ~= nil then
          result.properties[key] = false
        end
      end
      if equal(result.condition, source.condition) then result.condition = nil end
      if next(result.properties) == nil and result.condition == nil then return end
    end
    return result
  end

  function reconciler.status() return copy(diagnostics) end

  function reconciler.documentDiagnostic() return diagnostics['$document'] end

  function reconciler.source(id) return sources[id] and copy(sources[id]) end

  function reconciler.entry(id) return entries[id] and copy(entries[id]) end

  function reconciler.info(id)
    local source, entry = sources[id], entries[id]
    if not source and not entry and not transients[id] then return end
    return {
      id = id,
      source = source and copy(source),
      entry = entry and copy(entry),
      diagnostic = diagnostics[id],
      transient = transients[id] ~= nil,
      transientPlaylist = transients[id] and copy(transients[id]),
    }
  end

  ---What `info` gives, without copying any of it. For reading only.
  function reconciler.view(id)
    local source, entry, transient = sources[id], entries[id], transients[id]
    if not source and not entry and not transient then return end
    return {
      id = id,
      source = source,
      entry = entry,
      diagnostic = diagnostics[id],
      transient = transient ~= nil,
      transientPlaylist = transient,
    }
  end

  function reconciler.ids()
    local ids, seen = {}, {}
    for id in pairs(sources) do
      ids[#ids + 1], seen[id] = id, true
    end
    for id in pairs(entries) do
      if not seen[id] then
        ids[#ids + 1], seen[id] = id, true
      end
    end
    for id in pairs(transients) do
      if not seen[id] then
        ids[#ids + 1], seen[id] = id, true
      end
    end
    table.sort(ids)
    return ids
  end
  return reconciler
end
return PlaylistReconciler
