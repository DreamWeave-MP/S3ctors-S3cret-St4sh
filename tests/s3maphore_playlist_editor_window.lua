---@omw-context none

---The playlist editor's window on the real H3UI and the real playlist catalog. The engine and the
---music manager are stand-ins; a click calls the handlers the engine would.

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/s3maphore_playlist_editor_window%.lua$' or '.'

package.path = table.concat({
  StrFormat('%s/content/h3lp_yours3lf/?.lua', root),
  StrFormat('%s/content/h3lp_yours3lf/?/init.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?.lua', root),
  StrFormat('%s/content/s3maphore/00 Core/?/init.lua', root),
  StrFormat('%s/tests/?.lua', root),
  package.path,
}, ';')

local function noop() end

---@param actual any
---@param expected any
---@param message string
---@return nil
local function assertEqual(actual, expected, message)
  assert(
    actual == expected,
    StrFormat('%s: expected %s, got %s', message, tostring(expected), tostring(actual))
  )
end

local Vector = {}
Vector.__index = Vector
local function vector(x, y, z, w) return setmetatable({ x = x, y = y, z = z, w = w }, Vector) end
Vector.__add = function(a, b) return vector(a.x + b.x, a.y + b.y) end
Vector.__sub = function(a, b) return vector(a.x - b.x, a.y - b.y) end
Vector.__mul = function(a, scale) return vector(a.x * scale, a.y * scale) end
Vector.__eq = function(a, b) return a.x == b.x and a.y == b.y and a.z == b.z and a.w == b.w end

local ContentMethods = {
  add = function(content, child) content[#content + 1] = child end,
  insert = function(content, index, child) table.insert(content, index, child) end,
}

local Content = {
  __index = function(content, key)
    if type(key) ~= 'string' then return end
    for index = 1, #content do
      local child = rawget(content, index)
      if type(child) == 'table' and child.name == key then return child end
    end
    return ContentMethods[key]
  end,
}

local elements = {}

---An Element is userdata in the engine, which is how H3UI tells one from a layout.
local function create(layout)
  local element = newproxy(true)
  local fields = { layout = layout, destroyed = false, updates = 0 }
  function fields.update() fields.updates = fields.updates + 1 end
  function fields.destroy() fields.destroyed = true end
  local metatable = getmetatable(element)
  metatable.__index = fields
  metatable.__newindex = fields
  elements[#elements + 1] = element
  return element
end

local stored = {}
local function section(name)
  stored[name] = stored[name] or {}
  local values = stored[name]
  return {
    get = function(_, key) return values[key] end,
    set = function(_, key, value) values[key] = value end,
    asTable = function() return values end,
    subscribe = noop,
    setLifeTime = noop,
  }
end

-- H3UI tells a color from a table by its engine type, which each runtime reports its own way.
local IsLuau = _VERSION == 'Luau'
local Colors = setmetatable({}, { __mode = 'k' })
if IsLuau then
  local builtinTypeof = typeof
  typeof = function(value) return Colors[value] and 'openmw.util.Color' or builtinTypeof(value) end
end

local function color(r, g, b, a)
  local value = newproxy(true)
  Colors[value] = true
  getmetatable(value).__index = {
    __type = not IsLuau and { name = 'Misc::Color' } or nil,
    r = r,
    g = g,
    b = b,
    a = a or 1,
    asHex = function() return 'ffffff' end,
  }
  return value
end

local messages, uiModes, screen = {}, {}, vector(1920, 1080)
local Music = { 'music/explore/one.mp3', 'music/explore/two.mp3', 'music/battle/three.mp3' }

local Interfaces = {
  UI = {
    MODE = { Interface = 'Interface' },
    setMode = function(mode) uiModes = { mode } end,
    removeMode = function() uiModes = {} end,
  },
  MWUI = { templates = {} },
}

local modules = {
  ['openmw.async'] = {
    callback = function(_, callback) return callback end,
    newUnsavableSimulationTimer = noop,
  },
  ['openmw.core'] = {
    getSimulationTime = function() return 1 end,
    API_REVISION = 200,
    contentFiles = { has = function() return false end, indexOf = noop, list = {} },
    dialogue = { journal = { records = {} } },
    factions = { records = {} },
    regions = {
      records = {
        { id = 'west gash region', name = 'West Gash' },
        { id = 'ashlands region', name = 'Ashlands' },
        ['ashlands region'] = { id = 'ashlands region', name = 'Ashlands' },
        ['west gash region'] = { id = 'west gash region', name = 'West Gash' },
      },
    },
    weather = { records = {} },
    getGMST = noop,
    getRealTime = function() return 0 end,
    l10n = require('support.l10n').l10n,
    sendGlobalEvent = noop,
  },
  ['openmw.input'] = {
    CONTROLLER_BUTTON = { LeftShoulder = 1, RightShoulder = 2, Y = 3, B = 4 },
    KEY = { Escape = 41, F6 = 63, F7 = 64, F8 = 65 },
    getKeyName = function(code) return StrFormat('key %d', code) end,
    isKeyPressed = function() return false end,
    isMouseButtonPressed = function() return false end,
  },
  ['openmw.interfaces'] = Interfaces,
  ['openmw.self'] = {
    cell = { id = 'balmora, guild of mages', isExterior = false },
    position = { x = 100, y = 200, z = 300 },
    sendEvent = noop,
  },
  ['openmw.storage'] = {
    LIFE_TIME = { GameSession = 1 },
    globalSection = section,
    playerSection = section,
  },
  ['openmw.ui'] = {
    ALIGNMENT = { Start = 0, Center = 1, End = 2 },
    TYPE = {
      Container = 'Container',
      Flex = 'Flex',
      Image = 'Image',
      Text = 'Text',
      TextEdit = 'TextEdit',
      Widget = 'Widget',
    },
    _getUiModeStack = function() return uiModes end,
    content = function(children)
      local content = setmetatable({}, Content)
      for index = 1, #children do
        content[index] = children[index]
      end
      return content
    end,
    create = create,
    layers = setmetatable({ indexOf = function() return 1 end }, {
      __index = function() return { name = 'Windows', size = screen } end,
    }),
    screenSize = function() return screen end,
    showMessage = function(text) messages[#messages + 1] = text end,
    texture = function(value) return value end,
  },
  ['openmw.types'] = require 'support.recordStores' {
    Activator = { { id = 'active_shrine', name = 'Shrine' } },
    Creature = { { id = 'vivec_god', name = 'Vivec' } },
    NPC = { { id = 'caius cosades', name = 'Caius Cosades' } },
    Static = { 'ex_dae_azura' },
  },
  ['openmw.util'] = {
    clamp = function(value, low, high) return math.max(low, math.min(value, high)) end,
    color = {
      commaString = function() return color(1, 1, 1) end,
      hex = function() return color(1, 1, 1) end,
      rgb = color,
      rgba = color,
    },
    loadCode = function(code, environment) return setfenv(assert(loadstring(code)), environment) end,
    vector2 = vector,
    vector3 = vector,
    vector4 = vector,
  },
  ['openmw.vfs'] = {
    fileExists = function(path)
      for index = 1, #Music do
        if Music[index] == path then return true end
      end
      return false
    end,
    pathsWithPrefix = function()
      local index = 0
      return function()
        index = index + 1
        return Music[index]
      end
    end,
  },
  ['scripts.omw.mwui.constants'] = {
    border = 2,
    headerColor = color(1, 1, 1),
    normalColor = color(1, 1, 1),
    padding = 2,
    textHeaderSize = 16,
    textNormalSize = 16,
    thickBorder = 4,
    whiteTexture = {},
  },
  ['scripts.s3.music.nearby.lookedAt'] = function() return 'ex_dae_azura' end,
  ['scripts.s3.music.playlistRules'] = { rules = {} },
  ['scripts.s3.music.playlistState'] = {
    objectsByRecord = { active_shrine = 1, fargoth = 1 },
    cellId = 'balmora, guild of mages',
    cellName = 'balmora, guild of mages',
    nearestRegion = 'west gash region',
  },
}

modules['scripts.s3.music.musicManager'] = {
  INTERRUPT = { Me = 0, Other = 1, Never = 2 },
  battlePlaylists = {},
  explorePlaylists = {},
  specialPlaylists = {},
  priorityThenRegistration = noop,
  registeredPlaylists = {},
  unregisterPlaylist = noop,
}

-- What plays: the last song that was started, and what the buttons asked for.
local heard = { nowPlaying = {}, skips = 0 }
modules['scripts.s3.music.musicManager'].getNowPlaying = function() return heard.nowPlaying end
modules['scripts.s3.music.musicManager'].isSilent = function() return heard.silent == true end
modules['scripts.s3.music.musicManager'].requestSkip = function() heard.skips = heard.skips + 1 end
modules['scripts.s3.music.musicSettings'] = { MusicEnabled = true }
modules['scripts.s3.music.musicManager'].overrideMusicEnabled = function(enabled)
  modules['scripts.s3.music.musicSettings'].MusicEnabled = enabled
end
modules['scripts.s3.music.silenceManager'] = { time = 0 }
modules['openmw.ambient'] = { isMusicPlaying = function() return heard.track ~= nil end }

modules['scripts.s3.music.musicManager'].registerPlaylist = function(playlist)
  modules['scripts.s3.music.musicManager'].registeredPlaylists[playlist.id] = playlist
end

local HallLink = 'https://www.example.com/hall'
local HallNeeds = { { name = 'A hall', link = HallLink }, { name = 'your own' } }

-- The sets that ship, one alone and two in a group.
local Yaml = {
  ['halls.yaml'] = {
    set = { id = 'halls', title = 'Great Halls', needs = HallNeeds, replaces = { 'fields' } },
    playlists = { Halls = 'Halls' },
  },
  ['fields.yaml'] = {
    set = { id = 'fields', title = 'Wide Fields', group = 'Outdoors', enabled = false },
    playlists = { Fields = 'Fields' },
  },
  ['woods.yaml'] = {
    set = { id = 'woods', title = 'Deep Woods', group = 'Outdoors' },
  },
}
modules['openmw.markup'] = {
  decodeYaml = require('support.yaml').decode,
  loadYaml = function(path) return Yaml[path] end,
}

for name, module in next, modules do
  package.loaded[name] = module
end

-- What the menu script gives them the first time. Silence is off, for a start.
for _, group in ipairs(require 'scripts.s3.music.settingList') do
  section(group.section)
  for _, setting in ipairs(group.settings) do
    stored[group.section][setting.key] = setting.default
  end
end
stored.SettingsS3MusicSilenceConfig.GlobalSilenceToggle = false
section 'OMWInputBindings'
for _, trigger in next, require 'scripts.s3.music.keyBindings' do
  local slot = trigger.slots[1]
  stored.OMWInputBindings[slot.id] = { button = slot.default, device = 'keyboard' }
end

local Registry = require 'scripts.s3.music.musicMetadata'
modules['scripts.s3.music.musicManager'].playlistMetadata = Registry

Interfaces.H3UI = require 'scripts.h3.ui'

local Catalog = require 'scripts.s3.music.playlistCatalog'
local Editor = require 'scripts.s3.music.playlistEditor'
local Focus = require('scripts.h3.ui.services').focus
local UpdateQueue = require 'scripts.h3.ui.updateQueue'

---@param id string
---@param priority integer
---@return nil
local function addSource(id, priority)
  Catalog.registerSource({
    id = id,
    priority = priority,
    tracks = { Music[1], Music[2] },
    isValidCallback = function() return false end,
  }, 'playlists/test.lua')
end

addSource('Halls', 900)
addSource('Fields', 800)
addSource('Fight', 150)
Catalog.finishLoading()
Editor.init()

local Player = require 'scripts.s3.music.player'
Player.connect {
  interrupt = noop,
  replay = noop,
  resume = function() heard.track = nil end,
  stream = function(track) heard.track = track end,
}

---@return nil
local function frame()
  Focus.flush()
  UpdateQueue.flush()
end

---Every control on screen in order, with the names that lead to it.
---@param visit fun(layout: openmw.ui.Layout, path: string): boolean?
---@return openmw.ui.Layout?
local function walk(visit)
  local function step(node, path)
    if type(node) == 'userdata' then
      assert(not node.destroyed, 'a destroyed Element is still on screen')
      node = node.layout
    end
    if node.name then path = StrFormat('%s/%s', path, node.name) end
    if visit(node, path) then return node end

    local content = node.content
    for index = 1, content and #content or 0 do
      local found = step(rawget(content, index), path)
      if found then return found end
    end
  end

  for index = #elements, 1, -1 do
    local element = elements[index]
    if not element.destroyed and element.layout.layer then
      local found = step(element, '')
      if found then return found end
    end
  end
end

---@param suffix string
---@return openmw.ui.Layout?
local function find(suffix)
  return walk(function(_, path) return path:sub(-#suffix) == suffix end)
end

---@param text string
---@return boolean
local function shows(text)
  return walk(function(layout)
    local shown = layout.props and layout.props.text
    return type(shown) == 'string' and shown:find(text, 1, true) ~= nil
  end) ~= nil
end

---@param suffix string
---@return nil
local function click(suffix)
  local target = assert(find(suffix), StrFormat('nothing on screen is named %s', suffix))
  local handler = target.events and target.events.mouseClick
  assert(handler, StrFormat('%s cannot be clicked', suffix))
  handler({ button = 1, position = vector(0, 0), offset = vector(0, 0) }, target)
  frame()
end

---@param suffix string
---@param text string
---@return nil
local function typeIn(suffix, text)
  local start = assert(find(suffix), StrFormat('nothing on screen is named %s', suffix))
  local function field(node)
    if type(node) == 'userdata' then node = node.layout end
    if node.type == 'TextEdit' then return node end
    for index = 1, node.content and #node.content or 0 do
      local found = field(rawget(node.content, index))
      if found then return found end
    end
  end
  local target = assert(field(start), StrFormat('%s holds no text field', suffix))
  target.events.textChanged(text, target)
  frame()
end

---Add a rule, found by searching the list of them.
---@param query string
---@param id string
---@return nil
local function addRule(query, id)
  click 'add/condition'
  typeIn('choices', query)
  click(StrFormat('h3ui_scroll_content/%s', id))
end

---@param intent H3UI.FocusIntent
---@return nil
local function press(intent)
  Focus.deliver(intent)
  frame()
end

---What the engine does on Escape and on a controller's B: it leaves the mode, then says so.
---@return nil
local function escape()
  uiModes = {}
  Editor.onInterfaceLeft(nil)
  frame()
end

---@param category 'Explore'|'Battle'|'Special'|'Missing'
---@return string ids
local function listed(category)
  local rows, ids = Catalog.sections()[category], {}
  for index = 1, #rows do
    ids[index] = rows[index].id
  end
  return table.concat(ids, ' ')
end

local function testWindowOpensOnAPlaylist()
  Editor.toggle()
  frame()
  assert(Editor.isVisible(), 'the window opens')
  assertEqual(uiModes[1], 'Interface', 'the game waits while it is open')
  assert(
    find 'category/tab_3' and not find 'category/tab_4',
    'nothing is missing, so there is no list of it'
  )
  assert(find 'playlists/h3ui_scroll_viewport/h3ui_scroll_content/Halls', 'the list holds them')
  assert(shows 'own check', 'a playlist with a callback says so')

  click 'actions/share'
  assert(shows 'code in its own file', 'Share says why it cannot')
end

local function testEditsSurviveChangesToTheTree()
  click 'h3ui_scroll_content/Halls'
  click 'c/summary'
  assert(shows 'Decided by code', 'what cannot be opened explains itself')
  addRule('health', 'normalizedHealth')
  typeIn('c2_value/value', '40')
  assert(shows 'Your health: less than 40%', 'the summary follows what is typed')
  assert(shows 'own check', 'a rule goes beside what the file decides')

  -- The page is not drawn again while typing, so its buttons must not work from an older tree.
  click 'add/group'
  assert(shows 'Your health: less than 40%', 'a new group leaves the typed value alone')
  assert(shows 'At least one of these is true', 'the group is there')

  click 'c2/summary'
  click 'c2_actions/negate'
  assert(shows 'Your health: 40% or more', 'the opposite is said in plain words')
end

local function testInvalidValuesCannotBeSaved()
  typeIn('c2_value/value', 'half')
  assert(shows 'Enter a number.', 'the field says what is wrong')
  local events = assert(find 'actions/save').events
  assert(not (events and events.mouseClick), 'and there is no saving it')

  typeIn('c2_value/value', '25')
  assert(not shows 'Enter a number.', 'until it is right')
  click 'actions/save'
  assert(Catalog.entry 'Halls', 'then it saves')
  assert(not shows 'Edited', 'and the list says so with a color')
end

local function testListValues()
  addRule('place has the flextag', 'cellHasTag')
  assert(shows 'Never plays until', 'an empty list of values warns')
  local fields
  walk(function(layout, path)
    if layout.name == 'addValue' and path:find '/c%d' then
      fields = path:match '/(c[^/]+)/addValue$'
    end
  end)
  click(StrFormat('%s/addValue', fields))
  typeIn(StrFormat('%s_1/value', fields), 'dwemer')
  assert(not shows 'Never plays until', 'typing one takes the warning away')
  assert(shows 'dwemer', 'and shows in the summary')

  -- What the game has a list of is picked from it.
  addRule('region', 'region')
  fields = fields:gsub('^c(%d+)', function(index) return StrFormat('c%d', index + 1) end)
  click(StrFormat('%s/choose', fields))
  click 'h3ui_scroll_content/ashlands region'
  assert(shows 'Added', 'and marked there')
  press 'cancel'
  assert(shows 'The region is Ashlands', 'by its name')
  click(StrFormat('%s/here', fields))
  assert(shows 'The region is Ashlands or West Gash', 'and so is where the player is')
end

local function testObjectsNearby()
  addRule('object is near you, by', 'nearObject')
  assert(shows '2000 units', 'a distance is there from the start')
  local fields
  walk(function(layout, path)
    if layout.name == 'here' and path:find '/c%d' then fields = path:match '/(c[^/]+)/here$' end
  end)
  click(StrFormat('%s/here', fields))
  assert(shows 'You are within 2000 units of ex_dae_azura', 'what the player looks at')
  click(StrFormat('%s/choose', fields))
  assert(shows 'Shrine', 'what is around is offered, by name too')
  assert(not shows 'fargoth', 'but not who walks off')
  click 'h3ui_scroll_content/active_shrine'
  press 'cancel'
  assert(shows 'units of ex_dae_azura or active_shrine', 'and picked')

  click(StrFormat('%s/addValue', fields))
  typeIn(StrFormat('%s_3/value', fields), 'ex_dae_azurra')
  assert(shows 'No object has the ID ex_dae_azurra.', 'a typo is pointed out')
  typeIn(StrFormat('%s_3/value', fields), 'ex_dae_azura')
  assert(not shows 'No object has the ID', 'until it is right')
end

local function testLeavingAsks()
  click 'h3ui_scroll_content/Fields'
  assert(shows 'Unsaved changes', 'leaving unsaved work asks first')
  press 'cancel'
  assert(not shows 'Unsaved changes', 'Cancel closes the question')
  assert(shows 'Your health', 'and stays')

  escape()
  assert(Editor.isVisible(), 'Escape leaves the open condition before the window')
  escape()
  assert(shows 'Unsaved changes', 'and then asks')
  assertEqual(uiModes[1], 'Interface', 'with the window back')
  escape()
  assert(Editor.isVisible() and not shows 'Unsaved changes', 'Escape answers no as well')

  click 'h3ui_scroll_content/Fields'
  click 'Dialog/discard'
  assert(not shows 'Your health', 'Discard goes on to the other playlist')
end

local function testSwitchingOff()
  local rows = Catalog.sections().Explore
  for index = 1, #rows do
    assert(rows[index].status ~= 'Off', 'a playlist nobody switched off is not listed as off')
  end
  click 'actions/active'
  click 'actions/save'
  assertEqual(Catalog.entry('Fields').properties.active, false, 'the switch is saved')
  local isDark = false
  walk(function(layout, path)
    local props = layout.props
    if path:find('h3ui_scroll_content/Fields', 1, true) and props and props.text == 'Fields' then
      isDark = props.alpha ~= nil and props.alpha < 1
    end
  end)
  assert(isDark, 'and the list has its name darker')
  assert(not shows 'Off', 'without a word about it')
  assert(shows 'Won\'t play', 'and so does the line under its name')
  assert(shows 'Saved. Save your game too', 'and what is left to do')
  click 'tabs/tab_2'
  click 'tabs/tab_1'
end

local function testTracks()
  click 'tabs/tab_2'
  assert(shows '1. one', 'tracks are numbered')
  click 'h3ui_scroll_content/track_2'
  click 'song/up'
  assert(shows '1. two', 'Up moves the picked one')
  press 'remove'
  assert(not shows '1. two', 'and Remove takes it out')
  click 'song/addTracks'
  click 'h3ui_scroll_content/music/battle/three.mp3'
  assert(shows 'Added', 'the browser marks what is in')
  press 'cancel'
  assert(shows '2. three', 'and Cancel goes back to the list')
end

---A song goes to the next playlist that is picked, and to nothing else that is clicked on the way.
---@return nil
local function testCopyingASong()
  local fight = 'h3ui_scroll_content/Fight'
  click 'h3ui_scroll_content/track_2'
  click 'song/copyTo'
  assertEqual(messages[#messages], 'Copied "three". Now pick a playlist.', 'it says what')

  click 'category/tab_2'
  assert(shows '2. three', 'another category leaves the playlist open')
  click 'views/tab_3'
  click 'views/tab_1'
  assert(not Catalog.entry 'Fight', 'and neither that nor another view copies anything')

  click(fight)
  local tracks = Catalog.draft('Fight').properties.tracks
  assertEqual(table.concat(tracks, ' '), table.concat(Music, ' '), 'the song is added at the end')
  assertEqual(messages[#messages], 'Added "three" to "Fight".', 'and says where')
  assert(shows '2. three', 'the open playlist stays open, with what is not saved')
  local saved = Catalog.draft('Fields').properties.tracks
  assertEqual(saved[2], Music[2], 'nor is that saved along with it')

  click 'song/copyTo'
  click(fight)
  assertEqual(messages[#messages], '"Fight" already has this song.', 'it says why not')
  assertEqual(#Catalog.draft('Fight').properties.tracks, 3, 'a song is not added twice')
  press 'cancel'
  click(fight)
  assert(find 'Dialog/cancel', 'after Cancel a playlist is opened as ever')
  click 'Dialog/cancel'

  Catalog.delete 'Fight'
  Editor.refresh()
  click 'category/tab_1'
end

---Settings are stored as they are changed, and a number only once it can be used.
---@return nil
local function testSettings()
  local music = stored.SettingsS3Music
  local silence = stored.SettingsS3MusicSilenceConfig
  click 'views/tab_4'
  assert(shows 'Play music', 'the first group is open')
  assert(not find 'actions/reset' or not find('actions/reset').events.mouseClick, 'as it came')
  click 'BannerEnabled/value'
  assertEqual(music.BannerEnabled, true, 'a switch is stored')
  click 'actions/reset'
  assertEqual(music.BannerEnabled, false, 'and Reset puts it back')

  local function help() return find('body/help').props.text end
  assertEqual(help(), '', 'nothing is explained by itself')
  find('h3ui_scroll_content/BannerEnabled').events.focusGain()
  assert(help():find 'top of the screen', 'what the pointer is on is')
  find('h3ui_scroll_content/BannerEnabled').events.focusLoss()
  assertEqual(help(), '', 'until it leaves')
  click 'FadeOutDuration/more'
  assertEqual(music.FadeOutDuration, 1.5, 'a number goes up a step')
  click 'FadeOutDuration/less'
  click 'FadeOutDuration/less'
  click 'FadeOutDuration/less'
  click 'FadeOutDuration/less'
  assertEqual(music.FadeOutDuration, 0, 'and down as far as it can')
  Focus.focus(Focus.top(), find 'DebugEnable/value')
  assert(help():find 'openmw.log', 'and so is what has focus')
  click 'actions/reset'

  click 'groups/group4'
  assert(not find 'GlobalSilenceChance/value', 'what silence is like waits for there to be any')
  click 'GlobalSilenceToggle/value'
  typeIn('GlobalSilenceChance/value', '40')
  assertEqual(silence.GlobalSilenceChance, 0.4, 'a percentage is stored as a share')
  typeIn('ExploreSilenceMin/value', '500')
  assert(shows 'The longest must not be shorter', 'the header says what is wrong')
  assertEqual(silence.ExploreSilenceMin, 0, 'and it is not stored')
  typeIn('ExploreSilenceMin/value', '5')
  assert(not shows 'The longest must not be shorter', 'until it is right')
  assertEqual(silence.ExploreSilenceMin, 5, 'then it is')
  click 'views/tab_1'
end

---@return nil
local function testPickingKeys()
  local bindings = stored.OMWInputBindings
  local open, skip = 'S3maphoreOpenPlaylists.keyboard', 'S3maphoreSkipSong.keyboard'
  click 'views/tab_4'
  click 'groups/group5'
  assert(shows 'key 63', 'each key is shown')
  local clear = find(StrFormat('%s/clear', open)).events
  assert(not (clear and clear.mouseClick), 'the window keeps its only key')
  assert(not Focus.press('keyboard', 70), 'a key is only a key')

  click(StrFormat('%s/pick', skip))
  assert(shows 'Press a key', 'until one is asked for')
  assert(Editor.isPickingKey(), 'and no trigger goes off meanwhile')
  assert(Focus.press('controller', 1), 'a button is not a key')
  assert(Focus.press('keyboard', 64), 'one that is taken')
  assertEqual(messages[#messages], 'That is already used for: Previous song.', 'is refused')
  Focus.press('keyboard', 70)
  frame()
  assertEqual(bindings[skip].button, 70, 'the next is stored')
  assert(shows 'key 70' and not shows 'Press a key', 'and shown')
  assert(Editor.isPickingKey(), 'the press that did it pulls no trigger')
  Editor.update()
  assert(not Editor.isPickingKey(), 'but the one after it does')

  click(StrFormat('%s/pick', skip))
  Focus.press('keyboard', 41)
  escape()
  assert(Editor.isVisible() and not shows 'Press a key', 'Escape stops waiting, and no more')
  click(StrFormat('%s/clear', skip))
  assertEqual(bindings[skip].button, nil, 'a key can be taken away')
  click 'actions/reset'
  assertEqual(bindings[skip].button, 65, 'and Reset brings them all back')
  assertEqual(bindings['S3maphoreSkipSong.controller'], nil, 'and leaves no trace of the others')
  click 'views/tab_1'
end

local function testMakingAStinger()
  assert(not find 'category/tab_4', 'there are no stingers to list')
  click 'new/new'
  typeIn('playlistName', 'Fanfare')
  click 'category/previous'
  assert(shows 'As a short cue' and shows 'Finding a new place', 'what sets it off is asked')
  click 'trigger/next'
  assert(shows 'Gaining a level', 'one is picked')
  click 'actions/create'
  click 'h3ui_scroll_content/music/explore/one.mp3'
  click 'browser/done'
  click 'actions/save'
  assertEqual(listed 'Stinger', 'Fanfare', 'it is saved without being asked about everywhere')
  assertEqual(listed 'Explore', 'Fields Halls', 'and apart from other playlists')
  assert(find 'category/tab_4' and find 'h3ui_scroll_content/Fanfare', 'the list has them now')
  click 'tabs/tab_3'
  assert(not find 'priorityTier/open' and not find 'borrow/pick', 'nothing here is of no use to it')
  click 'trigger/previous'
  click 'trigger/next'
  assert(shows 'It waits for: Gaining a level.', 'the line under its name says for what')
  assert(not find 'fadeOut', 'one over the music fades nothing out')
  click 'trigger/next'
  click 'stingerMode/next'
  assert(find 'fadeOut', 'one instead of the music does')
  typeIn('stingerCooldown', '-1')
  assert(shows 'Must be 0 or more.', 'a mistake is named')
  typeIn('stingerCooldown', '30')
  click 'actions/save'
  local properties = Catalog.entry('Fanfare').properties
  assertEqual(properties.trigger, 'questStarted', 'the trigger')
  assertEqual(properties.stinger.mode, 'replace', 'the mode')
  assertEqual(properties.stinger.cooldown, 30, 'the time after it')

  click 'actions/share'
  assert(shows 'trigger = "questStarted"', 'its Lua says so too')
  local shared = find('lua/text').props.text
  press 'cancel'
  click 'actions/revert'
  click 'Dialog/confirm'
  assertEqual(listed 'Stinger', '', 'it is gone')

  click 'new/new'
  click 'actions/paste'
  typeIn('shared', shared)
  click 'actions/open'
  click 'actions/save'
  assertEqual(listed 'Stinger', 'Fanfare', 'a shared one is a stinger again')
  assertEqual(Catalog.entry('Fanfare').properties.stinger.cooldown, 30, 'as it was')

  click 'tabs/tab_1'
  addRule('talking to...', 'talkingTo')
  click 'values1/choose'
  assert(shows 'Vivec' and shows 'Caius Cosades', 'people, and creatures one can talk to')
  click 'h3ui_scroll_content/vivec_god'
  click 'chooser/done'
  assert(shows 'You are talking to Vivec', 'by name')
  click 'actions/revert'
  click 'Dialog/confirm'
  click 'category/tab_1'
end

local function testProperties()
  click 'tabs/tab_3'
  click 'priorityTier/open'
  assert(not find 'tier_BattleMod/choice', 'a playlist cannot change its kind')
  press 'cancel'
  assert(not find 'tier_City/choice', 'Cancel closes the tiers')

  click 'priorityTier/open'
  click 'tier_CellMatch/choice'
  assert(shows 'Places with a name in common' and shows '700', 'picking one shows it')
  assert(not find 'tier_City/choice', 'and closes them')

  -- The page is drawn again at each step, and the button that was pressed stays the one in focus.
  Focus.focus(assert(Focus.top()), assert(find 'priorityStep/step-1'))
  frame()
  press 'activate'
  press 'activate'
  assert(shows '698', 'the steps move the number')
  click 'actions/save'
  assertEqual(Catalog.entry('Fields').properties.priority, 698, 'and saved')
  assert(shows 'Saved. Save your game too', 'which says what is left to do')

  click 'priorityTier/open'
  click 'tier_Never/choice'
  assert(not find 'priorityStep/step1', 'Never has nothing to step from')
  click 'priorityTier/open'
  click 'tier_Explore/choice'
  local up = assert(find 'priorityStep/step1')
  assert(not (up.events and up.events.mouseClick), 'nothing goes past the last tier')
end

---The arrows stay put while the value between them changes, and the pointer explains the value.
---@return nil
local function testInterruptModes()
  click 'tabs/tab_3'
  local value = assert(find 'interruptMode/value')
  local width, text = value.props.size.x, value.props.text
  local move = { position = vector(100, 100), offset = vector(0, 0) }

  local selector = assert(find 'interruptMode/interruptMode')
  selector.events.mouseMove(move, selector)
  frame()
  local help = assert(find 'Tooltip').props.position
  assert(help.y > 100, 'the tooltip is clear of the pointer')

  local seen = {}
  for _ = 1, 4 do
    click 'interruptMode/next'
    value = assert(find 'interruptMode/value')
    assertEqual(value.props.size.x, width, 'every value has the same width')
    assert(not seen[value.props.text], 'each click shows another')
    seen[value.props.text] = true
  end
  assertEqual(value.props.text, text, 'after the last comes the first')

  selector = assert(find 'interruptMode/interruptMode')
  click 'interruptMode/previous'
  assert(shows 'Start at once, cutting off other music', 'and before the first the last')
  selector.events.mouseMove(move, selector)
  frame()
  assert(shows 'even over one that finishes its song', 'the tooltip is about the value shown')
  selector.events.focusLoss(nil, selector)
  frame()
  assert(not find 'Tooltip', 'and goes when the pointer does')

  selector.events.mouseMove(move, selector)
  click 'tabs/tab_2'
  assert(not find 'Tooltip', 'or when the page does')
  click 'actions/revert'
  click 'Dialog/confirm'
end

---A search made from far down a list shows its few matches from the top.
---@return nil
local function testSearchingAfterScrolling()
  for index = 1, 60 do
    addSource(StrFormat('Filler %02d', index), 1000)
  end
  Editor.refresh()
  frame()

  local view = assert(
    walk(
      function(layout, path)
        return path:find('playlists', 1, true)
          and layout.events ~= nil
          and layout.events.mouseWheel ~= nil
      end
    )
  )
  local at = { position = vector(100, 300), offset = vector(100, 200), delta = -1 }
  view.events.mouseMove(at, view)
  for _ = 1, 60 do
    view.events.mouseWheel(at, view)
  end
  frame()
  assert(not find 'h3ui_scroll_content/Fields', 'the list was not scrolled')

  typeIn('playlists', 'fields')
  assert(find 'h3ui_scroll_content/Fields', 'the one match is not shown')
  typeIn('playlists', '')

  for index = 1, 60 do
    Catalog.removeSource(StrFormat('Filler %02d', index))
  end
  Editor.refresh()
  frame()
end

---What an action drew: Elements it made, and those it updated, by the name of their layout.
---@param action fun()
---@return integer made
---@return string redrawn
local function drawn(action)
  local before, updates = #elements, {}
  for index = 1, before do
    updates[index] = elements[index].updates
  end
  action()
  frame()
  local names = {}
  for index = 1, before do
    local element = elements[index]
    if not element.destroyed and element.updates > updates[index] then
      names[#names + 1] = element.layout.name or '?'
    end
  end
  table.sort(names)
  return #elements - before, table.concat(names, ' ')
end

---The pointer, the wheel and a track that moves redraw what changed, not the page around it.
---@return nil
local function testRedrawsAreSmall()
  local tracks = { 'music/explore/one.mp3', 'music/explore/two.mp3', 'music/battle/three.mp3' }
  Catalog.registerSource({
    id = 'Order',
    priority = 1000,
    tracks = tracks,
    isValidCallback = function() return true end,
  }, 'playlists/order.lua')
  Editor.refresh()
  frame()

  local list = find 'list'
  local made, redrawn = drawn(function() click 'h3ui_scroll_content/Order' end)
  assertEqual(find 'list', list, 'the list is not built again for a playlist picked in it')
  click 'tabs/tab_2'

  click 'h3ui_scroll_content/track_1'
  made, redrawn = drawn(function() click 'song/down' end)
  assertEqual(made, 0, 'a song that moves builds no Element')
  assertEqual(redrawn, 'buttons header tracks', 'it redraws the buttons and the list')

  local up = assert(find 'song/up')
  made, redrawn = drawn(function() up.events.focusGain(nil, up) end)
  assertEqual(made, 0, 'a button under the pointer builds nothing')
  assertEqual(redrawn, 'buttons', 'and redraws the buttons alone')
  up.events.focusLoss(nil, up)

  click 'actions/revert'
  click 'Dialog/confirm'
  click 'h3ui_scroll_content/Fields'
  Catalog.removeSource 'Order'
  Editor.refresh()
  frame()
end

---@return nil
local function testListIsInOrderOfName()
  -- By priority and ID these would be the other way round.
  addSource('b playlist', 300)
  addSource('A playlist', 1000)
  Editor.refresh()
  frame()
  local order = {}
  walk(function(layout, path)
    if path:find('playlists/', 1, true) and path:find 'h3ui_scroll_content/[^/]+$' then
      order[#order + 1] = layout.name
    end
  end)
  assertEqual(table.concat(order, ', '), 'A playlist, b playlist, Fields, Halls', 'sorted by name')
  Catalog.removeSource 'b playlist'
  Catalog.removeSource 'A playlist'

  click 'category/tab_2'
  assert(not find 'h3ui_scroll_content/Halls', 'each category has its own list')
  local named = 0
  walk(function(layout)
    if layout.props and layout.props.text == 'Fight' then named = named + 1 end
  end)
  assertEqual(named, 2, 'and opens the first of it')
  click 'category/tab_1'
  assert(find 'h3ui_scroll_content/Halls', 'and it goes back')
end

---A name too long for its line takes as many as it needs, and the rows after it make room.
---@return nil
local function testLongNamesWrap()
  local id = 'Project Cyrodiil - Abecean Shores/Kingdom of Anvil and the Gold Coast'
  addSource(id, 1000)
  Editor.refresh()
  frame()
  local long = assert(find(StrFormat('h3ui_scroll_content/%s', id)), 'the row is there')
  local short = assert(find 'h3ui_scroll_content/Halls')
  assertEqual(short.props.size.y, 20, 'a short name takes one line')
  assertEqual(long.props.size.y, 52, 'this one breaks after Abecean and after Gold')
  Catalog.removeSource(id)
  Editor.refresh()
  frame()
end

---Every nested group's card is inside the one around it, and every line inside the last.
---@return nil
local function testCardsNest()
  click 'tabs/tab_1'
  if find 'opaque/replace' then click 'opaque/replace' end
  click 'add/group'
  local cards = {}
  walk(function(layout, path)
    if layout.name == 'card' and path:find('conditions', 1, true) then
      cards[#cards + 1] = layout
    end
  end)
  assert(#cards >= 2, 'a group has a card of its own')
  local outer = cards[#cards].props
  for index = 1, #cards - 1 do
    local inner = cards[index].props
    assert(inner.position.x > outer.position.x, 'an inner card is set in')
    assert(inner.position.y > outer.position.y, 'and starts below the top')
    assert(
      inner.position.x + inner.size.x < outer.position.x + outer.size.x
        and inner.position.y + inner.size.y < outer.position.y + outer.size.y,
      'and ends before the outer one does'
    )
  end
  click 'actions/revert'
  click 'Dialog/confirm'
end

local function testReverting()
  click 'actions/revert'
  assert(shows 'Throw away every edit', 'Revert asks')
  click 'Dialog/confirm'
  assertEqual(Catalog.entry 'Fields', nil, 'and then forgets the edits')
end

---Music for where the player stands: picked, made to reach farther, called something else, and removed.
---@return nil
local function testMusicHere()
  local Spots = require 'scripts.s3.music.musicSpots'
  require('scripts.s3.music.placements').set {}
  click 'views/tab_2'
  assert(shows 'Balmora, Guild Of Mages', 'the page says where the player is')
  assert(shows 'Around this spot', 'the smallest place comes first')
  assert(not find 'actions/remove', 'there is nothing to remove yet')

  click 'reachLine/more'
  assert(shows '3072', 'it can reach farther before there is any music')
  click 'h3ui_scroll_content/Fields'
  local spot = Spots.own()[1]
  assertEqual(spot.radius, 3072, 'and does')
  assertEqual(spot.x, 100, 'around the player')
  local id = 'Balmora, Guild Of Mages'
  assertEqual(Catalog.entry(id).properties.fallback.playlists[1], 'Fields', 'with the music picked')

  click 'reachLine/less'
  assertEqual(Spots.own()[1].radius, 2048, 'it changes at once')
  typeIn('spotName', 'Behind the counter')
  assertEqual(Spots.own()[1].name, 'Behind the counter', 'so does its name')
  assert(Registry.getPlaylistDisplayName(id) == 'Behind the counter', 'for its playlist too')
  click 'h3ui_scroll_content/Fight'
  assertEqual(#Spots.own(), 1, 'other music is for the same spot')
  assertEqual(Catalog.entry(id).properties.fallback.playlists[1], 'Fight', 'and takes its place')

  click 'actions/edit'
  assert(shows 'Behind the counter', 'it opens like any playlist')
  click 'actions/share'
  local shared = find('lua/text').props.text
  assert(shared:find('["radius"] = 2048', 1, true), 'the spot goes along with it')
  assert(shared:find('s3m_marker_medium', 1, true), 'and the marker that does the same')

  click 'views/tab_2'
  click 'actions/remove'
  click 'Dialog/confirm'
  assertEqual(#Spots.own(), 0, 'it can be removed')
  assertEqual(Catalog.entry(id), nil, 'with its playlist')

  click 'views/tab_1'
  click 'new/new'
  click 'actions/paste'
  typeIn('shared', shared)
  click 'actions/open'
  assertEqual(#Spots.own(), 0, 'what someone shared is not kept before it is saved')
  click 'actions/save'
  assertEqual(Spots.own()[1].radius, 2048, 'and then the spot is here again')

  click 'views/tab_2'
  click 'actions/remove'
  click 'Dialog/confirm'
  click 'views/tab_1'
  heard.skips = 0
end

local function testMakingAPlaylist()
  click 'new/new'
  typeIn('playlistName', 'Halls')
  assert(shows 'This name is taken.', 'names are taken once')
  typeIn('playlistName', 'Caverns')
  assert(shows 'Everywhere', 'it plays everywhere')
  click 'actions/create'
  assert(find 'browser/pick', 'the first thing it needs is music')
  click 'h3ui_scroll_content/music/explore/one.mp3'
  click 'browser/done'
  assert(shows 'Songs (1)', 'the tab counts them')
  assert(shows 'It has not been saved yet.', 'the line under its name says why it is quiet')

  click 'actions/save'
  assert(shows 'It will play everywhere', 'which saving asks about')
  click 'Dialog/cancel'
  assertEqual(Catalog.entry 'Caverns', nil, 'and does not do without an answer')
  click 'actions/save'
  click 'Dialog/save'
  assertEqual(listed 'Explore', 'Caverns Fields Halls', 'it is listed with the others')
  assertEqual(listed 'Missing', '', 'and is not missing a file it never had')
  assert(find 'h3ui_scroll_content/Caverns', 'the window shows it')

  click 'actions/share'
  assert(shows 'condition = When.all {}', 'its Lua is shown')
  assert(shows 'title: "Caverns"', 'its name goes along')
  assert(shows 'Needs 1 music file', 'and what else a friend needs')
  local shared = find('lua/text').props.text
  click 'share/songbook'
  assert(shows 'Name: Caverns', 'or the text of a book')
  assert(not shows 'condition =' and shows 'into a book in OpenMW-CS')
  click 'share/songbook'
  assertEqual(find('lua/text').props.text, shared, 'and back')
  click 'share/songbook'
  click 'share/close'
  click 'actions/share'
  assertEqual(find('lua/text').props.text, shared, 'the next one starts as a playlist file')

  -- One that a songbook cannot hold.
  local Reconciler = require 'scripts.s3.music.playlistReconciler'
  local validateEntry = Reconciler.validateEntry
  Reconciler.validateEntry = function() error('A songbook cannot say it', 0) end
  click 'share/songbook'
  Reconciler.validateEntry = validateEntry
  assert(shows 'A songbook cannot say it', 'the page says why')
  assertEqual(find('lua/text').props.text, shared, 'and what is there stays')
  assert(shows 'to paste under New playlist', 'with what to do with it')
  click 'share/songbook'
  assert(shows 'Name: Caverns' and not shows 'A songbook cannot say it', 'until it can be')
  press 'cancel'

  click 'actions/revert'
  assert(shows 'Delete "Caverns"', 'nothing but the editor defines it, so reverting deletes')
  click 'Dialog/confirm'
  assertEqual(listed 'Explore', 'Fields Halls', 'and it is gone')

  click 'new/new'
  click 'actions/paste'
  typeIn('shared', 'hello')
  click 'actions/open'
  assert(shows 'This is not a playlist', 'what is no playlist stays on the page')
  typeIn('shared', shared)
  click 'actions/open'
  assert(shows 'Caverns' and find('actions/save').events.mouseClick, 'a shared one is open to save')
  click 'actions/save'
  click 'Dialog/save'
  assertEqual(listed 'Explore', 'Caverns Fields Halls', 'and is back')
  click 'actions/revert'
  click 'Dialog/confirm'

  -- An answer to where it plays is its first rule.
  click 'new/new'
  typeIn('playlistName', 'Town')
  click 'place/next'
  click 'place/next'
  assert(shows 'Anywhere in Balmora', 'the town the player is in is offered')
  click 'actions/create'
  click 'browser/done'
  assert(shows 'It has no songs yet', 'without songs it does not play')
  click 'tabs/tab_1'
  assert(shows 'The place name contains balmora', 'and the rule is there to change')
  click 'actions/revert'
  click 'Dialog/confirm'
end

local function testMissingPlaylists()
  click 'h3ui_scroll_content/Halls'
  click 'tabs/tab_3'
  click 'randomize/randomize'
  click 'actions/save'
  Catalog.removeSource 'Halls'
  assertEqual(listed 'Missing', 'Halls', 'edits whose playlist file is gone are listed as missing')
  addSource('Halls', 900)
  assertEqual(listed 'Missing', '', 'until the file is back')
end

local function testAddons()
  local Sets = require 'scripts.s3.music.playlistSets'
  for path in next, Yaml do
    Registry.loadYamlFile(path)
  end
  require('scripts.s3.music.loadProblems').add('playlists/odd.lua', 'It is odd.', 'an error')

  click 'views/tab_3'
  assert(shows 'It is odd.', 'what went wrong comes first')
  assert(shows 'playlists/odd.lua', 'with the file it is in')

  click 'h3ui_scroll_content/addon2'
  assert(shows 'Needs: A hall', 'a set says what it needs')
  assert(shows 'Or: your own', 'or what does as well')
  local link = find 'link1/text'
  assertEqual(link.props.text, HallLink, 'and where to get it, to copy')
  link.events.textChanged('typed over', link)
  frame()
  assertEqual((find 'link1/text').props.text, HallLink, 'which typing does not change')
  assert(shows '2 songs found.', 'and what it has')
  assert(not shows 'instead of', 'a set that is off is not in its way')

  click 'h3ui_scroll_content/addon3'
  assert(shows '1 of 2 on. 2 songs found.', 'a group counts its sets')
  assert(shows 'None of its music is installed.', 'a set without its music says so')
  click 'set_fields/switch'
  Editor.refresh()
  frame()
  assertEqual(Sets.isOn 'fields', true, 'each has a switch of its own')
  assert(shows '2 of 2 on.', 'and the group follows')
  assert(shows 'Great Halls plays instead of it', 'a set that is in its way is named')

  click 'h3ui_scroll_content/addon2'
  assert(shows 'Plays instead of Wide Fields', 'from the other side too')
  click 'actions/switch'
  Editor.refresh()
  frame()
  assertEqual(Sets.isOn 'halls', false, 'a set alone is switched at the top')

  -- The sets of a group list theirs as well.
  click 'h3ui_scroll_content/addon3'
  click 'fields_playlist1/open'
  assert(shows 'Add-on: Wide Fields', 'a playlist says which set it is in')
  click 'actions/addon'
  assert(find 'set_fields/switch', 'and leads back to it')

  click 'h3ui_scroll_content/addon2'
  click 'playlist1/open'
  assert(find 'category/tab_1', 'its playlists open in the other view')
  assert(shows 'Great Halls is switched off', 'and say which set keeps them quiet')
  assert(not find 'h3ui_scroll_content/Halls', 'but are not listed while it is off')
  click 'actions/addon'
  assert(shows 'Needs: A hall', 'which leads back to it')
  click 'actions/switch'
  click 'views/tab_1'
end

---Names and credits, of a playlist and of its songs, and what it borrows.
---@return nil
local function testDetails()
  click 'h3ui_scroll_content/Halls'
  click 'tabs/tab_4'
  typeIn('titleLine/title', 'Halls of Stone')
  typeIn('descriptionLine/description', 'For halls.')
  click 'actions/save'
  assertEqual(Registry.getPlaylistDisplayName 'Halls', 'Halls of Stone', 'the name is saved')
  assert(find 'h3ui_scroll_content/Halls' and shows 'Halls of Stone', 'the list has the new name')
  typeIn('titleLine/title', '')
  assert(shows 'Enter a name.', 'it needs a name')

  click 'tabs/tab_2'
  click 'h3ui_scroll_content/track_1'
  click 'song/details'
  typeIn('titleLine/title', 'Stone Song')
  typeIn('artistLine/artist', 'A Dwarf')
  typeIn('yearLine/year', 'long ago')
  assert(shows 'Enter a year', 'a year is a number')
  typeIn('yearLine/year', '1999')
  click 'actions/done'
  assert(shows '1. Stone Song, by A Dwarf', 'the list has the new name')
  click 'actions/save'

  click 'tabs/tab_3'
  click 'silence/next'
  click 'silence/next'
  typeIn('silenceMin/silenceMin', '40')
  assert(shows 'must not be shorter', 'the shortest is not the longest')
  typeIn('silenceMin/silenceMin', '4')
  click 'borrow/pick'
  click 'h3ui_scroll_content/lend_Fields'
  click 'lending/done'
  typeIn('borrowChance/borrowChance', '25')
  click 'actions/save'
  local properties = Catalog.entry('Halls').properties
  assertEqual(properties.silenceBetweenTracks.min, 4, 'silence is saved')
  assertEqual(properties.fallback.playlists[1], 'Fields', 'and what it borrows from')
  assertEqual(properties.fallback.playlistChance, 0.25, 'and how often')

  click 'actions/revert'
  click 'Dialog/confirm'
  assert(not shows 'Halls of Stone', 'undoing brings back the name')
end

---@return nil
local function follow()
  Editor.update()
  frame()
end

local function testPlaying()
  local manager = modules['scripts.s3.music.musicManager']
  local settings = modules['scripts.s3.music.musicSettings']
  local silence = modules['scripts.s3.music.silenceManager']
  local halls = manager.registeredPlaylists.Halls
  assert(halls, 'the playlist is there')

  heard.track, heard.nowPlaying = Music[1], { playlistId = 'Halls', trackName = Music[1] }
  follow()
  assertEqual(
    find('player/halves/song').content[2].content[1].props.text,
    'Halls',
    'the strip says where the song is from'
  )
  click 'h3ui_scroll_content/Fields'
  click 'tabs/tab_3'
  click 'category/tab_2'
  click 'player/halves/buttons/playlist'
  assert(find 'h3ui_scroll_content/Halls', 'the strip leads to the list it is in')
  assert(shows 'Playing', 'and opens it')

  heard.track, silence.time = nil, 11.5
  follow()
  assert(shows 'Quiet for 12 more seconds', 'and counts down when it is quiet')
  silence.time = 0.5
  follow()
  assert(shows 'Quiet for 1 more second', 'to the last')
  silence.time = 0
  follow()
  assert(shows 'Nothing plays', 'and says when there is nothing')

  heard.silent, manager.currentPlaylist = true, halls
  follow()
  local song = find 'player/halves/song'
  assertEqual(song.content[1].content[1].props.text, 'Silence', 'silence on purpose has a name')
  assertEqual(song.content[2].content[1].props.text, 'Halls', 'and the playlist that keeps it')
  local following = assert(find 'player/halves/buttons/next')
  assert(not (following.events and following.events.mouseClick), 'there is no song to go on to')
  heard.silent, manager.currentPlaylist = nil, nil
  follow()

  click 'tabs/tab_3'
  click 'silent/silent'
  click 'actions/save'
  assertEqual(Catalog.entry('Halls').properties.silent, true, 'a playlist can be made silent')
  click 'silent/silent'
  click 'actions/save'
  assertEqual(Catalog.entry 'Halls', nil, 'and back')

  click 'player/halves/buttons/next'
  assertEqual(heard.skips, 1, 'Next asks for another song')
  click 'player/halves/buttons/music'
  assertEqual(settings.MusicEnabled, false, 'the switch turns the music off')
  follow()
  assert(shows 'Music is off', 'and the strip says so')
  click 'player/halves/buttons/music'
  follow()

  click 'h3ui_scroll_content/Halls'
  click 'tabs/tab_2'
  click 'actions/listen'
  follow()
  assertEqual(heard.track, halls.tracks[1], 'Listen plays the open playlist')
  assert(shows 'Listening to Halls', 'the strip says that it is listened to')
  click 'h3ui_scroll_content/track_2'
  assertEqual(heard.track, halls.tracks[1], 'picking a song does not play it')
  press 'use'
  follow()
  assertEqual(heard.track, halls.tracks[2], 'each song can be listened to')
  Editor.onControllerButton(1)
  assertEqual(heard.track, halls.tracks[1], 'the shoulder buttons go back')
  click 'player/halves/buttons/stop'
  follow()
  assertEqual(Player.isListening(), false, 'Stop ends it')

  click 'actions/listen'
  Editor.hide()
  frame()
  assertEqual(Player.isListening(), false, 'and so does closing the window')
  Editor.show()
  frame()
end

local function testMovingWithoutAPointer()
  assert(Focus.top(), 'the window takes intents')
  for _ = 1, 12 do
    press 'down'
  end
  assert(Focus.focused(assert(Focus.top())), 'Down finds a control')
  press 'activate'
  assert(Editor.isVisible(), 'and Activate works it')
end

local function testClosing()
  if Editor.isVisible() then Editor.toggle() end
  frame()
  if find 'Dialog/discard' then click 'Dialog/discard' end
  assert(not Editor.isVisible(), 'the window closes')
  assertEqual(uiModes[1], nil, 'and the game goes on')
  for index = 1, #elements do
    assert(elements[index].destroyed, 'nothing of it is left on screen')
  end

  screen = vector(640, 360)
  Editor.toggle()
  frame()
  assert(Editor.isVisible(), 'it opens on a screen smaller than it would like')
  Editor.toggle()
end

testWindowOpensOnAPlaylist()
testEditsSurviveChangesToTheTree()
testInvalidValuesCannotBeSaved()
testListValues()
testObjectsNearby()
testLeavingAsks()
testSwitchingOff()
testTracks()
testCopyingASong()
testSettings()
testPickingKeys()
testProperties()
testReverting()
testInterruptModes()
testSearchingAfterScrolling()
testRedrawsAreSmall()
testListIsInOrderOfName()
testLongNamesWrap()
testCardsNest()
testMusicHere()
testMakingAPlaylist()
testMakingAStinger()
testDetails()
testPlaying()
testMissingPlaylists()
testAddons()
testMovingWithoutAPointer()
testClosing()

print 'S3maphore playlist editor window tests passed'
