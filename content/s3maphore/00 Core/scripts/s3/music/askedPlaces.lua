---@module 'doc.s3maphoreTypes'
---@omw-context none

---Which places a condition asks for with the rule for music markers.

local AskedPlaces = {}

---@param node S3maphoreConditionNode
---@param visit fun(places: string[]) Is given the list in the rule itself.
---@return nil
local function eachRule(node, visit)
  if node.id == 'musicMarker' then visit(node.args[1]) end
  if node.child then eachRule(node.child, visit) end
  for index = 1, node.children and #node.children or 0 do
    eachRule(node.children[index], visit)
  end
end

---@param node S3maphoreConditionNode
---@param visit fun(place: string)
---@return nil
function AskedPlaces.each(node, visit)
  eachRule(node, function(places)
    for index = 1, #places do
      visit(places[index])
    end
  end)
end

---Whether a condition is only ever true in one place.
---@param node S3maphoreConditionNode
---@param place string
---@return boolean
function AskedPlaces.needs(node, place)
  if node.id == 'musicMarker' then return #node.args[1] == 1 and node.args[1][1] == place end
  if node.kind ~= 'and' then return false end
  for index = 1, #node.children do
    if AskedPlaces.needs(node.children[index], place) then return true end
  end
  return false
end

---Whether a condition is never true away from the music markers.
---@param node S3maphoreConditionNode
---@param own boolean? What to say of the playlist file's own condition.
---@return boolean
function AskedPlaces.onlyAtMarkers(node, own)
  if node.id == 'musicMarker' then return true end
  if node.kind == 'own' then return own or false end
  if node.kind ~= 'and' and node.kind ~= 'or' then return false end

  local isAnd = node.kind == 'and'
  for index = 1, #node.children do
    if AskedPlaces.onlyAtMarkers(node.children[index], own) == isAnd then return isAnd end
  end
  return not isAnd and #node.children > 0
end

---Have a condition ask for a place by another ID.
---@param node S3maphoreConditionNode Is changed.
---@param from string
---@param to string
---@return nil
function AskedPlaces.rename(node, from, to)
  eachRule(node, function(places)
    for index = 1, #places do
      if places[index] == from then places[index] = to end
    end
  end)
end

---Whether any playlist asks for a place, as it came or as it was edited.
---@param catalog S3maphorePlaylistCatalog
---@param place string
---@return boolean
function AskedPlaces.isAsked(catalog, place)
  local found = false

  ---@param condition S3maphoreStoredCondition?
  ---@return nil
  local function look(condition)
    if not condition or not condition.root then return end
    AskedPlaces.each(condition.root, function(asked) found = found or asked == place end)
  end

  local ids = catalog.ids()
  for index = 1, #ids do
    local record = catalog.view(ids[index])
    if record and not record.diagnostic then
      look(record.entry and record.entry.condition)
      look(record.source and record.source.condition)
    end
    if found then return true end
  end
  return false
end

return AskedPlaces
