---@module 'doc.s3maphoreTypes'
---@omw-context player

---Who the player is talking to, from when the conversation opens until it is over. The game stands
---still in the meantime, so playlists are picked again by an event and not by a look at the state.

local Interfaces = require 'openmw.interfaces'
local core = require 'openmw.core'
local gameSelf = require 'openmw.self'
local types = require 'openmw.types'

local PlaylistState = require 'scripts.s3.music.playlistState'
local StateFlags = require 'scripts.s3.music.enum.stateChangedFlags'

local StrLower = string.lower

local Speaker = {}

---What a speaker can be known by, the most exact first. `find` gives the record of a name, if there is
---one.
---@type S3maphoreSpeakerKind[]
Speaker.kinds = {
  {
    rule = 'talkingTo',
    find = function(id) return types.NPC.records[id] or types.Creature.records[id] end,
  },
  { rule = 'talkingToFaction', find = function(id) return core.factions.records[id] end },
  { rule = 'talkingToClass', find = function(id) return types.NPC.classes.records[id] end },
  { rule = 'talkingToRace', find = function(id) return types.NPC.races.records[id] end },
}

---@type string?
local speakerId

---@param actor openmw.LObject
---@return S3maphoreSpeaker
local function describe(actor)
  local speaker = { factions = {}, recordId = StrLower(actor.recordId) }
  if not types.NPC.objectIsInstance(actor) then return speaker end

  local record = types.NPC.records[actor.recordId]
  ---@cast record -nil
  speaker.class, speaker.race = StrLower(record.class), StrLower(record.race)
  local factions = types.NPC.getFactions(actor)
  for index = 1, #factions do
    speaker.factions[StrLower(factions[index])] = true
  end
  return speaker
end

---@param actor? openmw.LObject
---@return nil
local function set(actor)
  local id = actor and actor.id
  if id == speakerId then return end

  speakerId = id
  PlaylistState.speaker = actor and describe(actor) or nil
  PlaylistState.isTalking = actor ~= nil
  gameSelf:sendEvent('S3maphoreStateChanged', StateFlags.SPEAKER)
end

---Whether a conversation is open, though something else may be on top of it, such as barter.
---@return boolean
local function isDialogueOpen()
  local ui = Interfaces.UI
  local modes = ui.modes
  for index = 1, #modes do
    if modes[index] == ui.MODE.Dialogue then return true end
  end
  return false
end

---@param eventData { newMode: string?, arg: openmw.LObject? }
---@return nil
function Speaker.onUiModeChanged(eventData)
  if not isDialogueOpen() then
    set(nil)
  elseif eventData.newMode == Interfaces.UI.MODE.Dialogue and eventData.arg then
    set(eventData.arg)
  end
end

---Someone said something. That happens outside of conversations too, and what is voiced in passing
---can be heard during one with somebody else.
---@param eventData { actor: openmw.LObject, type: string }
---@return nil
function Speaker.onDialogueResponse(eventData)
  if eventData.type ~= 'voice' and eventData.type ~= 'journal' and isDialogueOpen() then
    set(eventData.actor)
  end
end

return Speaker
