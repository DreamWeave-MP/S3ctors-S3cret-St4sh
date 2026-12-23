---@module 'doc.s3maphoreTypes'
---@omw-context player

---The playlist being edited: the working copy, what is saved, and what stops it being saved.
---Nothing here draws anything.

local PlaylistConditions = require 'scripts.s3.music.playlistConditions'
local PlaylistExport = require 'scripts.s3.music.playlistExport'
local Text = require 'scripts.s3.music.text'

local MathHuge, Next, PCall, ToNumber, ToString = math.huge, next, pcall, tonumber, tostring

-- Ahead of every playlist that comes with S3maphore: whoever makes one wants to hear it.
local NewPriorities = { Explore = 300, Battle = 150, Special = 40 }

---@param message any
---@return string
local function plainMessage(message)
  return (ToString(message):gsub('^[^\n]-%.lua:%d+: ', ''):gsub('^%[string.-%]:%d+: ', ''))
end

---@param catalog S3maphorePlaylistCatalog
---@return S3maphorePlaylistEditorSession
local function new(catalog)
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

  ---@return nil
  local function forget()
    session.id, session.working, session.saved, session.readOnly = nil, nil, nil, nil
    session.invalid = {}
  end

  ---@param id string
  ---@return nil
  function session.open(id)
    forget()
    session.id = id

    if catalog.canEdit(id) then
      session.working = catalog.draft(id)
      session.saved = catalog.copy(session.working)
      return
    end

    local info = catalog.info(id)
    session.readOnly = catalog.documentDiagnostic()
      or info and info.diagnostic
      or Text(info and info.transient and 'ReadOnlyAdded' or 'ReadOnlyGone')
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
  ---@param category 'Explore'|'Battle'|'Special'
  ---@param condition? S3maphoreConditionNode When it plays. Always, if left out.
  ---@return string? problem
  function session.create(id, category, condition)
    local problem = session.idProblem(id)
    if problem then return problem end

    forget()
    session.id = id
    session.working = {
      kind = 'user',
      properties = { active = true, priority = NewPriorities[category], tracks = {} },
      condition = PlaylistConditions.serialize(condition or PlaylistConditions.all {}),
    }
  end

  ---@return boolean
  function session.dirty()
    if not session.working then return false end
    return Next(session.invalid) ~= nil
      or not session.saved
      or not catalog.equals(session.working, session.saved)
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

  ---@return boolean saved
  ---@return string? problem
  function session.save()
    local id, working = session.id, session.working
    if not id or not working then return false, Text 'ProblemNothingToSave' end

    local problem = session.problem()
    if problem then return false, problem end
    if not session.dirty() then return true end

    local ok, failure = PCall(function()
      local entry = catalog.delta(id, working)
      if entry then
        catalog.commit(id, entry)
      elseif catalog.entry(id) then
        catalog.delete(id)
      end
    end)
    if not ok then return false, plainMessage(failure) end

    session.open(id)
    return true
  end

  ---Whether there is anything saved or unsaved to throw away.
  ---@return boolean
  function session.canRevert()
    if not session.id or catalog.documentDiagnostic() then return false end
    return session.dirty() or catalog.entry(session.id) ~= nil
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

  ---@return string? lua
  ---@return string? problem
  function session.export()
    local problem = session.problem()
    if problem then return nil, problem end
    if PlaylistConditions.usesOwn(session.condition()) then return nil, Text 'ProblemShareOwn' end

    local ok, result =
      PCall(PlaylistExport, session.id, session.working, catalog.source(session.id))
    if ok then return result end
    return nil, plainMessage(result)
  end

  ---@param text string
  ---@return number? seconds Nil without a problem leaves it to the setting.
  ---@return string? problem
  function session.parseFadeOut(text)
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
