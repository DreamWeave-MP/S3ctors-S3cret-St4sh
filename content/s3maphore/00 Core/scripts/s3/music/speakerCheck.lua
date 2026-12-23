---@module 'doc.s3maphoreTypes'
---@omw-context player

---Finds the conditions that wait for someone who is not in the game, as a name that is misspelled is.

local Catalog = require 'scripts.s3.music.playlistCatalog'
local LoadProblems = require 'scripts.s3.music.loadProblems'
local MusicManager = require 'scripts.s3.music.musicManager'
local Speaker = require 'scripts.s3.music.speaker'
local Text = require 'scripts.s3.music.text'

local TableConcat, next = table.concat, next

---@type table<string, fun(id: string): any>
local finders = {}
for index = 1, #Speaker.kinds do
  finders[Speaker.kinds[index].rule] = Speaker.kinds[index].find
end

---Collect the names of each rule that has none the game knows.
---@param node S3maphoreConditionNode
---@param unknown string[]
---@return nil
local function collect(node, unknown)
  if node.child then return collect(node.child, unknown) end
  for index = 1, node.children and #node.children or 0 do
    collect(node.children[index], unknown)
  end

  local find = node.kind == 'rule' and finders[node.id]
  if not find then return end
  local names = node.args[1]
  for index = 1, #names do
    if find(names[index]) then return end
  end
  for index = 1, #names do
    unknown[#unknown + 1] = names[index]
  end
end

---Report them to whoever wrote the file. One whose music is not installed plays nothing anyway.
---@return nil
return function()
  local ids = Catalog.ids()
  for index = 1, #ids do
    local id = ids[index]
    local record = Catalog.view(id)
    local source = record and record.source
    local playlist = MusicManager.registeredPlaylists[id]
    if source and playlist and next(playlist.tracks) ~= nil then
      local unknown = {}
      collect(source.condition.root, unknown)
      if #unknown > 0 then
        LoadProblems.add(
          source.owner,
          Text('SpeakerMissing', {
            names = TableConcat(unknown, Text 'ListSeparator'),
            playlist = id,
          })
        )
      end
    end
  end
end
