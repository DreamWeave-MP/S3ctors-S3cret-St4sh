---@module 'doc.s3maphoreTypes'
---@omw-context player

---Takes in what the global script says about global variables, has playlists picked again, and names
---the playlists that ask for a variable there is none of.

local gameSelf = require 'openmw.self'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local GlobalVariables = require 'scripts.s3.music.globalVariables'
local LoadProblems = require 'scripts.s3.music.loadProblems'
local MusicManager = require 'scripts.s3.music.musicManager'
local Text = require 'scripts.s3.music.text'

local StrFormat, next, print = string.format, next, print

local GlobalVariableWatcher = {}

---The variables there are none of, until the playlists that ask for them were named.
---@type string[]
local missing = {}

---Whether a condition asks about a variable.
---@param node S3maphoreConditionNode
---@param name string
---@return boolean
local function asksFor(node, name)
  if node.child then return asksFor(node.child, name) end
  if node.id == 'globalVariable' then
    local variables = node.args[1]
    for index = 1, #variables do
      if variables[index].name == name then return true end
    end
  end

  local children = node.children or {}
  for index = 1, #children do
    if asksFor(children[index], name) then return true end
  end
  return false
end

---@param name string
---@return nil
local function reportMissing(name)
  local ids, named = Catalog.ids(), false
  for index = 1, #ids do
    local id = ids[index]
    local record = Catalog.view(id)
    local source, entry = record and record.source, record and record.entry
    local condition = entry and entry.condition or source and source.condition
    if condition and condition.root and asksFor(condition.root, name) then
      named = true
      LoadProblems.add(
        source and source.owner or id,
        Text('GlobalVariableMissing', { playlist = id, variable = name })
      )
    end
  end

  if not named then
    print(
      StrFormat(
        '[ S3MAPHORE ]: The code of a playlist asks for the global variable "%s", which there is none of.',
        name
      )
    )
  end
end

---Take in what the global script says. It says so while the game is paused as well.
---@param news S3maphoreGlobalVariableNews
---@return nil
function GlobalVariableWatcher.receive(news)
  if news.names then GlobalVariables.setNames(news.names) end

  local unknown = news.missing or {}
  for index = 1, #unknown do
    missing[#missing + 1] = unknown[index]
  end

  if not news.values then return end
  for name, value in next, news.values do
    GlobalVariables.values[name] = value
  end
  gameSelf:sendEvent('S3maphoreStateChanged', MusicManager.STATE_FLAGS.GLOBAL)
end

---Every playlist is loaded by the time this is called.
---@return nil
function GlobalVariableWatcher.update()
  if not missing[1] then return end
  for index = 1, #missing do
    reportMissing(missing[index])
    missing[index] = nil
  end
end

return GlobalVariableWatcher
