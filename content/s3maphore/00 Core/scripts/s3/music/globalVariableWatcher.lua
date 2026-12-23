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

---The playlists that were named, by the missing variable they ask for.
---@type table<string, table<string, true>>
local named = {}

---Name a playlist for every missing variable its condition asks about.
---@param node S3maphoreConditionNode
---@param id string
---@param file string
---@return nil
local function report(node, id, file)
  if node.child then return report(node.child, id, file) end

  if node.id == 'globalVariable' then
    local variables = node.args[1]
    for index = 1, #variables do
      local playlists = named[variables[index].name]
      if playlists and not playlists[id] then
        playlists[id] = true
        LoadProblems.add(
          file,
          Text('GlobalVariableMissing', { playlist = id, variable = variables[index].name })
        )
      end
    end
  end

  local children = node.children or {}
  for index = 1, #children do
    report(children[index], id, file)
  end
end

---Take in what the global script says. It says so while the game is paused as well.
---@param news S3maphoreGlobalVariableNews
---@return nil
function GlobalVariableWatcher.receive(news)
  if news.names then GlobalVariables.setNames(news.names) end
  if news.missing then GlobalVariables.addMissing(news.missing) end

  if not news.values then return end
  for name, value in next, news.values do
    GlobalVariables.values[name] = value
  end
  gameSelf:sendEvent('S3maphoreStateChanged', MusicManager.STATE_FLAGS.GLOBAL)
end

---Every playlist is loaded by the time this is called.
---@return nil
function GlobalVariableWatcher.update()
  if not GlobalVariables.missingAsked then return end
  GlobalVariables.missingAsked = false

  ---@type table<string, true>
  local new = {}
  for name in next, GlobalVariables.missing do
    if not named[name] then
      named[name], new[name] = {}, true
    end
  end

  local ids = Catalog.ids()
  for index = 1, #ids do
    local id = ids[index]
    local record = Catalog.view(id)
    local source, entry = record and record.source, record and record.entry
    local condition = entry and entry.condition or source and source.condition
    if condition and condition.root then
      report(condition.root, id, source and source.owner or id)
    end
  end

  for name in next, new do
    if not next(named[name]) then
      print(
        StrFormat(
          '[ S3MAPHORE ]: The code of a playlist asks for the global variable "%s", which there is none of.',
          name
        )
      )
    end
  end
end

return GlobalVariableWatcher
