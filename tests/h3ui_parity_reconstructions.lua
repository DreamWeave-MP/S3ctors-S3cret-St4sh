---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_parity_reconstructions%.lua$' or '.'

package.path = StrFormat('%s/content/h3lp_yours3lf/?.lua;%s', root, package.path)

local Gmst = {
  fUnarmoredBase1 = 0.1,
  fUnarmoredBase2 = 0.065,
  sAllTab = 'All',
  sApparelTab = 'Apparel',
  sArmor = 'Armor',
  sBack = 'Back',
  sBarter = 'Barter',
  sBirthSign = 'Birthsign',
  sBounty = 'Bounty',
  sClass = 'Class',
  sCostChance = 'Cost/Chance',
  sCostCharge = 'Cost/Charge',
  sDelete = 'Delete',
  sFatigue = 'Fatigue',
  sGoodbye = 'Goodbye',
  sHealth = 'Health',
  sLevel = 'Level',
  sMagic = 'Magicka',
  sMagicItem = 'Magic Items',
  sMagicTab = 'Magic',
  sMiscTab = 'Misc',
  sPersuasion = 'Persuasion',
  sPowers = 'Powers',
  sRace = 'Race',
  sReputation = 'Reputation',
  sServiceTrainingTitle = 'Training',
  sSkillClassMajor = 'Major Skills',
  sSkillClassMinor = 'Minor Skills',
  sSkillClassMisc = 'Misc Skills',
  sSkillHandtohand = 'Hand-to-hand',
  sSpells = 'Spells',
  sTakeAll = 'Take All',
  sWeaponTab = 'Weapon',
  sClassChoiceMenu1 = 'Answer questions',
  sClassChoiceMenu2 = 'Pick a class',
  sClassChoiceMenu3 = 'Create a class',
  sName = 'Name',
  sNext = 'Next',
  sRest = 'Rest',
  sRestIllegal = 'Resting here is illegal.',
  sRestMenu2 = 'hours',
  sRestMenu3 = 'Rest a while',
  sTake = 'Take',
  sUntilHealed = 'Until Healed',
  sWait = 'Wait',
}

-- What the player's cell and health are, which decide the rest window's texts and buttons.
local Player = { health = 50, noSleep = false }

local L10n = {
  Calendar = { am = 'a.m.', day = 'Day', month3 = 'First Seed', pm = 'p.m.' },
  Interface = {
    Cancel = 'Cancel',
    Close = 'Close',
    No = 'No',
    None = 'None',
    OK = 'OK',
    Yes = 'Yes',
  },
  OMWEngine = { QuitGameConfirmation = 'Quit the game?' },
}

-- What the windows about the player and the world read: the game state of a test.
local World = {
  attributes = { { id = 'strength', name = 'Strength' }, { id = 'luck', name = 'Luck' } },
  skills = {
    { id = 'block', name = 'Block' },
    { id = 'acrobatics', name = 'Acrobatics' },
    { id = 'sneak', name = 'Sneak' },
    { id = 'unarmored', name = 'Unarmored' },
  },
  spells = {},
  carried = {},
  worn = {},
  effects = {},
  basket = {},
}

local function vector2(x, y)
  return setmetatable({ x = x, y = y }, {
    __add = function(left, right) return vector2(left.x + right.x, left.y + right.y) end,
    __sub = function(left, right) return vector2(left.x - right.x, left.y - right.y) end,
    __index = {
      length = function(vector) return math.sqrt(vector.x * vector.x + vector.y * vector.y) end,
    },
  })
end

package.preload['openmw.core'] = function()
  return {
    magic = {
      ENCHANTMENT_TYPE = { CastOnce = 0, CastOnUse = 2 },
      SPELL_TYPE = { Power = 5, Spell = 0 },
      effects = { records = { shield = { icon = 'icons/shield.dds' } } },
      enchantments = { records = { spark = { charge = 40, cost = 5, type = 2 } } },
    },
    stats = {
      Attribute = { records = World.attributes },
      Skill = {
        record = function(id)
          for index = 1, #World.skills do
            if World.skills[index].id == id then return World.skills[index] end
          end
        end,
        records = World.skills,
      },
    },
    getGameTime = function() return (16 * 24 + 14) * 3600 end,
    getGMST = function(name) return Gmst[name] end,
    l10n = function(context)
      return function(key) return L10n[context][key] end
    end,
  }
end
package.preload['openmw.self'] = function()
  return {
    cell = {
      hasTag = function(_, tag)
        assert(tag == 'NoSleep')
        return Player.noSleep
      end,
    },
    object = 'player',
    position = vector2(0, 0),
  }
end
package.preload['openmw.types'] = function()
  local function inventory(items)
    return { getAll = function() return items end }
  end

  -- A kind of item: its records by id, and whether an object is one of it.
  local function kind(records)
    local items
    items = {
      objectIsInstance = function(object) return object.type == items end,
      record = function(object)
        local id = type(object) == 'table' and object.recordId or object
        return assert(records[id], id)
      end,
    }
    return items
  end

  local types = {
    Actor = {
      EQUIPMENT_SLOT = { CarriedRight = 16 },
      activeEffects = function() return World.effects end,
      getCapacity = function() return 150.5 end,
      getEncumbrance = function() return 9.25 end,
      getEquipment = function() return { [16] = World.weapon } end,
      getSelectedEnchantedItem = function() return nil end,
      getSelectedSpell = function() return World.selectedSpell end,
      hasEquipped = function(_, item) return World.worn[item] == true end,
      inventory = function() return inventory(World.carried) end,
      spells = function() return World.spells end,
      stats = {
        attributes = {
          luck = function() return { modified = 41.9 } end,
          strength = function() return { modified = 30 } end,
        },
        dynamic = {
          fatigue = function() return { base = 200, current = 180, modifier = 0 } end,
          health = function() return { base = 50, current = Player.health, modifier = 0 } end,
          magicka = function() return { base = 30, current = 40, modifier = 10 } end,
        },
        level = function() return { current = 3 } end,
      },
    },
    Apparatus = kind {},
    Armor = kind {},
    Book = kind {},
    Clothing = kind { shirt = { icon = 'icons/shirt.dds', name = 'Shirt' } },
    Container = {
      inventory = function(object)
        assert(object.recordId == 'basket')
        return inventory(World.basket)
      end,
      record = function(object)
        assert(object.recordId == 'basket')
        return { name = 'Basket' }
      end,
    },
    Ingredient = kind {
      ingred_ash_yam_01 = { icon = 'icons/yam.dds', name = 'Ash Yam' },
      ingred_bread = { icon = 'icons/bread.dds', name = 'Bread' },
    },
    Item = { itemData = function() return { enchantmentCharge = 12.5 } end },
    Light = kind {},
    Lockpick = kind {},
    Miscellaneous = kind { gold = { icon = 'icons/gold.dds', name = 'Gold' } },
    NPC = {
      classes = {
        record = function(id)
          assert(id == 'acrobat')
          return {
            majorSkills = { 'acrobatics' },
            minorSkills = { 'sneak' },
            name = 'Acrobat',
          }
        end,
      },
      getDisposition = function(actor, player)
        assert(actor.recordId == 'clerk' and player.object == 'player')
        return 40
      end,
      races = {
        record = function(id)
          assert(id == 'dark elf')
          return { name = 'Dark Elf' }
        end,
      },
      record = function(object)
        if object.recordId == 'clerk' then
          return { name = 'Clerk', servicesOffered = { Misc = World.clerkTrades, Training = true } }
        end
        assert(object == 'player' or object.object == 'player')
        return { class = 'acrobat', name = 'Nerevar', race = 'dark elf' }
      end,
      stats = {
        skills = setmetatable({}, {
          __index = function(_, id)
            return function() return { modified = id == 'sneak' and 12.7 or 5 } end
          end,
        }),
      },
    },
    Player = {
      birthSigns = {
        record = function(id)
          assert(id == 'lady')
          return { name = 'The Lady' }
        end,
      },
      getBirthSign = function() return World.sign end,
      getCrimeLevel = function() return 40 end,
    },
    Potion = kind {},
    Probe = kind {},
    Repair = kind {},
    Weapon = kind {
      sparksword = { enchant = 'spark', icon = 'icons/sword.dds', name = 'Spark Sword' },
    },
  }
  World.types = types
  return types
end
package.preload['scripts.h3.parity.target'] = function()
  return function(recordId) return World.near[recordId] end
end
package.preload['openmw.input'] = function()
  return { isMouseButtonPressed = function() return false end }
end
package.preload['openmw_aux.calendar'] = function()
  return {
    formatGameTime = function(format, time)
      assert(format == '*t')
      assert(time == (16 * 24 + 14) * 3600)
      return { day = 17, hour = 14, month = 3 }
    end,
  }
end
package.preload['openmw.async'] = function()
  return { callback = function(_, callback) return callback end }
end
package.preload['openmw.interfaces'] = function() return {} end
package.preload['openmw.ui'] = function()
  local function content(value)
    return setmetatable({}, {
      __index = function(_, key) return value[key] end,
      __len = function() return #value end,
    })
  end

  local modal = { size = { x = 1280, y = 720 } }
  return {
    ALIGNMENT = { Center = 'Center', End = 'End', Start = 'Start' },
    TYPE = {
      Container = 'Container',
      Flex = 'Flex',
      Image = 'Image',
      Text = 'Text',
      TextEdit = 'TextEdit',
      Widget = 'Widget',
    },
    content = content,
    layers = setmetatable({ modal, { size = vector2(1920, 1080) } }, {
      __index = {
        indexOf = function(name) return name == 'Modal' and 1 or name == 'Windows' and 2 or nil end,
      },
    }),
    screenSize = function() return { x = 1280, y = 720 } end,
    texture = function(value) return value end,
  }
end
package.preload['openmw.util'] = function()
  return {
    clamp = function(value, minimum, maximum) return math.max(minimum, math.min(value, maximum)) end,
    color = {
      rgb = function(red, green, blue) return { red, green, blue } end,
      rgba = function(red, green, blue, alpha) return { red, green, blue, alpha } end,
    },
    vector2 = vector2,
    vector4 = function(x, y, z, w) return { x = x, y = y, z = z, w = w } end,
  }
end
package.preload['scripts.omw.mwui.constants'] = function()
  return { padding = 2, border = 2, thickBorder = 4, whiteTexture = { path = 'white' } }
end
-- The real appearance module has no themes until scripts.h3.ui has loaded in the same script, and
-- every script gets its own copy of both. The mock refuses in the same way.
local facadeLoaded = false
package.preload['scripts.h3.ui'] = function()
  facadeLoaded = true
  return {}
end
package.preload['scripts.h3.ui.appearance'] = function()
  local chrome = require 'scripts.h3.ui.chrome'
  local tokens = {
    ['border.normal'] = 2,
    ['color.background'] = 'background',
    ['color.chromeBorder'] = 'chrome-border',
    ['color.text'] = 'text-color',
    ['spacing.padding'] = 2,
    ['textSize.normal'] = 16,
    ['texture.white'] = 'white',
    ['transparency.chrome'] = 0.75,
    ['transparency.menu'] = 0.84,
  }
  return {
    chrome = function(path)
      assert(facadeLoaded, 'H3 UI appearance is not initialized')
      return chrome.resolve(nil, path)
    end,
    token = function(path)
      assert(facadeLoaded, 'H3 UI appearance is not initialized')
      return tokens[path]
    end,
  }
end

-- Numbers no vanilla layout has, so a reconstruction that follows them read them from here.
local SyntheticMetrics = {
  layouts = {
    confirmation_dialog = {
      widgets = {
        {
          layer = 'Modal',
          position = { 0, 0, 330, 120 },
          skin = 'TestDialog',
          type = 'Window',
          widgets = {
            {
              name = 'Message',
              position = { 16, 8, 300, 120 },
              properties = { { 'TextAlign', 'Top HCenter' } },
              type = 'EditBox',
            },
            {
              position = { 0, 80, 330, 30 },
              type = 'VBox',
              widgets = {
                {
                  properties = { { 'Spacing', '11' } },
                  type = 'HBox',
                  widgets = {
                    {
                      name = 'OkButton',
                      properties = { { 'Caption', '#{Interface:Yes}' } },
                      type = 'AutoSizedButton',
                    },
                    {
                      name = 'CancelButton',
                      properties = { { 'Caption', '#{Interface:No}' } },
                      type = 'AutoSizedButton',
                    },
                  },
                },
              },
            },
          },
        },
      },
    },
    count_window = {
      widgets = {
        {
          layer = 'Modal',
          position = { 0, 0, 500, 130 },
          skin = 'TestDialog',
          type = 'Window',
          widgets = {
            {
              align = 'Left Top HStretch',
              name = 'LabelText',
              position = { 0, 3, 490, 20 },
              type = 'TextBox',
            },
            {
              align = 'Right Top',
              name = 'ItemEdit',
              position = { 400, 30, 70, 20 },
              type = 'NumericEditBox',
            },
            { align = 'Top', name = 'Centred', position = { 10, 60, 50, 10 }, type = 'TextBox' },
            {
              align = 'Left Top HStretch',
              name = 'CountSlider',
              position = { 7, 90, 470, 18 },
              type = 'ScrollBar',
            },
          },
        },
      },
    },
    infobox = { widgets = { { layer = 'Modal', skin = 'TestDialog', type = 'Window' } } },
    interactive_messagebox = {
      widgets = { { layer = 'Modal', skin = 'TestDialog', type = 'Window' } },
    },
    messagebox = {
      widgets = {
        {
          layer = 'Notification',
          properties = { { 'Padding', '13' } },
          skin = 'HUD_Box',
          type = 'VBox',
          widgets = {
            {
              position = { 0, 0, 250, 0 },
              properties = { { 'TextAlign', 'Center' } },
              type = 'AutoSizedEditBox',
            },
          },
        },
      },
    },
    text_input = {
      widgets = {
        {
          layer = 'Modal',
          position = { 0, 0, 310, 90 },
          skin = 'TestDialog',
          type = 'Window',
          widgets = {
            { name = 'LabelT', position = { 5, 7, 290, 17 }, type = 'TextBox' },
            {
              name = 'TextEdit',
              position = { 5, 27, 290, 29 },
              skin = 'TestEdit',
              type = 'EditBox',
            },
            {
              name = 'OKButton',
              position = { 250, 59, 40, 22 },
              properties = { { 'ExpandDirection', 'Left' }, { 'Caption', '#{Interface:OK}' } },
              type = 'AutoSizedButton',
            },
          },
        },
      },
    },
    wait_dialog = {
      widgets = {
        {
          layer = 'Windows',
          properties = { { 'Padding', '9' }, { 'Spacing', '5' } },
          skin = 'TestDialog',
          type = 'VBox',
          widgets = {
            { name = 'DateTimeText', type = 'AutoSizedTextBox' },
            { name = 'HourSlider', position = { 0, 0, 450, 18 }, type = 'ScrollBar' },
          },
        },
      },
    },
  },
  skins = {
    MW_Button = { basis = { { offset = { 5, 3, 126, 16 } } }, size = { 136, 24 } },
    TestDialog = {
      children = { { name = 'Client', offset = { 5, 5, 240, 44 } } },
      size = { 250, 54 },
    },
    TestEdit = {
      children = { { name = 'Client', offset = { 3, 1, 500, 17 } } },
      size = { 512, 20 },
    },
  },
}

local function load(metrics)
  package.loaded['scripts.h3.parity.reconstructions'] = nil
  package.loaded['scripts.h3.parity.vanillaMetrics'] = nil
  package.preload['scripts.h3.parity.vanillaMetrics'] = metrics and function() return metrics end
    or nil
  return require 'scripts.h3.parity.reconstructions'
end

local function each(layout, visit)
  visit(layout)

  local template = layout.template
  local sources = { layout.content, template and template.content }
  for source = 1, 2 do
    local content = sources[source]
    if content then
      for index = 1, #content do
        each(content[index], visit)
      end
    end
  end
end

local function texts(layout)
  local found = {}
  each(layout, function(node)
    if node.type == 'Text' or node.type == 'TextEdit' then found[#found + 1] = node.props.text end
  end)
  return table.concat(found, '|')
end

local function nodeWithText(layout, wanted)
  local found
  each(layout, function(node)
    if node.props and node.props.text == wanted then found = node end
  end)
  return assert(found, wanted)
end

local function nodeWhere(layout, test)
  local found
  each(layout, function(node)
    if not found and test(node) then found = node end
  end)
  return found
end

local function same(vector, x, y) return vector and vector.x == x and vector.y == y end

local Entry = {
  messagebox = { layout = 'messagebox', opens = { text = 'A fixed message.' } },
  interactive_messagebox = { layout = 'interactive_messagebox', opens = { text = 'Asked.' } },
}

local function testTwelveReconstructions()
  local reconstructions = load(SyntheticMetrics)
  local names = {}
  for name in next, reconstructions do
    names[#names + 1] = name
  end
  table.sort(names)

  assert(
    table.concat(names, ',')
      == 'confirmation_dialog,container_window,count_window,dialogue_window,infobox,interactive_messagebox,inventory_window,messagebox,spell_window,stats_window,text_input,wait_dialog'
  )
end

-- The inset an auto-sized dialog keeps on each side, and the blank heights down its column.
local function hasSides(layout, sides)
  return nodeWhere(
    layout,
    function(node)
      return node.external
        and node.external.slot
        and node.props
        and same(node.props.position, sides, 0)
    end
  ) ~= nil
end

local function hasBlank(layout, height)
  return nodeWhere(
    layout,
    function(node)
      return node.type == 'Widget'
        and not node.content
        and node.props
        and same(node.props.size, 0, height)
    end
  ) ~= nil
end

local function testCountWindowFollowsTheMetrics()
  local layout = load(SyntheticMetrics).count_window()

  -- 320 wide (CountDialog's minimum for a short name), the declared 130 tall, centred in the
  -- 1280x720 layer by integer division.
  assert(same(layout.props.size, 320, 130))
  assert(same(layout.props.position, 480, 295))
  assert(layout.layer == 'Modal')
  assert(texts(layout) == 'Take|5|')

  -- The children sit in the frame's client area, 5 pixels in on every side.
  assert(
    nodeWhere(
      layout,
      function(node)
        return node.name == 'h3ui_content'
          and same(node.props.position, 5, 5)
          and same(node.props.size, -10, -10)
      end
    )
  )

  -- The client area was declared 250 - (250 - 240) = 490 wide: HStretch keeps the child's 0 margin
  -- by stretching with its parent, Right keeps its distance to the far edge, and Top alone centres.
  local label = nodeWithText(layout, 'Take')
  assert(same(label.props.size, 0, 20) and same(label.props.relativeSize, 1, 0))
  assert(same(label.props.position, 0, 3))

  local edit = nodeWhere(
    layout,
    function(node) return node.props and same(node.props.position, 400 - 490, 30) end
  )
  assert(edit and same(edit.props.relativePosition, 1, 0) and same(edit.props.size, 70, 20))

  local centred = nodeWithText(layout, '')
  assert(same(centred.props.relativePosition, 0.5, 0) and same(centred.props.anchor, 0.5, 0))
end

local function testTextInputKeepsItsDeclaredGeometry()
  local layout = load(SyntheticMetrics).text_input()

  assert(same(layout.props.size, 310, 90))
  assert(same(layout.props.position, 485, 315))
  assert(texts(layout) == 'Name|Nerevar|OK', texts(layout))

  local label = nodeWithText(layout, 'Name')
  assert(same(label.props.position, 5, 7) and same(label.props.size, 290, 17))

  -- The edit box is a frame of the declared size, and its text keeps the skin's Client margins:
  -- 3 and 1 in, 512 - 500 and 20 - 17 smaller.
  local frame = nodeWhere(
    layout,
    function(node) return node.props and same(node.props.position, 5, 27) end
  )
  assert(frame and same(frame.props.size, 290, 29))
  local edit = nodeWithText(layout, 'Nerevar')
  assert(edit.type == 'TextEdit')
  assert(same(edit.props.position, 3, 1) and same(edit.props.size, -12, -3))
  assert(same(edit.props.relativeSize, 1, 1) and edit.props.textAlignH == 'Start')

  -- The button sizes itself to its caption and, expanding to the left, keeps its right edge.
  local ok = nodeWhere(
    layout,
    function(node) return node.props and same(node.props.position, 250 + 40, 59) end
  )
  assert(ok and same(ok.props.anchor, 1, 0))
  assert(ok.props.size == nil and ok.props.relativeSize == nil)
end

local function testMessageBoxFollowsTheMetrics()
  local layout = load(SyntheticMetrics).messagebox(Entry.messagebox)
  assert(layout.layer == 'Notification')
  assert(same(layout.props.relativePosition, 0.5, 1) and same(layout.props.anchor, 0.5, 1))
  assert(same(layout.props.position, 0, -48))

  local message = nodeWithText(layout, 'A fixed message.')
  assert(same(message.props.size, 250, 0) and message.props.textAlignH == 'Center')
  -- The box is the declared width however short the text is.
  assert(
    nodeWhere(
      layout,
      function(node) return node.props and same(node.props.size, 250, 0) and node.type == 'Widget' end
    )
  )

  local padded = nodeWhere(
    layout,
    function(node)
      return node.external
        and node.external.slot
        and node.props
        and same(node.props.position, 13, 13)
    end
  )
  assert(padded, 'the surface is not padded by the layout Padding of 13')
end

local function testDialogsUseTheirTexts()
  local reconstructions = load(SyntheticMetrics)

  -- The frame is 5 thick. The message is declared 8 down; the button box is 30 tall and ends
  -- 110 - 80 - 30 = 0 above the client area's lower edge, so 5 above the window's; the engine's
  -- 60 leaves 60 - 13 - 30 - 5 = 12 between them, and its 24 leaves 12 on each side.
  local confirmation = reconstructions.confirmation_dialog()
  assert(texts(confirmation) == 'Quit the game?|Yes|No', texts(confirmation))
  assert(hasSides(confirmation, 12))
  assert(hasBlank(confirmation, 13) and hasBlank(confirmation, 12) and hasBlank(confirmation, 5))
  assert(
    nodeWhere(confirmation, function(node) return node.type == 'Flex' and node.props.gap == 11 end)
  )

  -- Ten above the text and below the buttons, with the frame, and three tens of extra width.
  local interactive = reconstructions.interactive_messagebox(Entry.interactive_messagebox)
  assert(texts(interactive) == 'Asked.|OK')
  assert(hasSides(interactive, 5 + 15))
  assert(hasBlank(interactive, 5 + 10) and hasBlank(interactive, 10))

  -- The main margin of 10 and the button margin of 6 on each side; the window's own height
  -- includes the frame, so the lower margin loses the frame's 5.
  local info = reconstructions.infobox()
  assert(texts(info) == 'Answer questions|Pick a class|Create a class|Back')
  assert(hasSides(info, 16))
  assert(hasBlank(info, 5 + 10) and hasBlank(info, 10 - 5))

  -- Padding 9 inside the frame's 5; the column's spacing of 5 comes off the first and last.
  local wait = reconstructions.wait_dialog()
  assert(texts(wait) == '17 First Seed (Day 16) 2 p.m.', texts(wait))
  assert(hasSides(wait, 5 + 9))
  assert(hasBlank(wait, 5 + 9 - 5))
end

local function testRestWindowFollowsThePlayer()
  local date = '17 First Seed (Day 16) 2 p.m.'

  Player.noSleep, Player.health = true, 20
  local illegal = texts(load(nil).wait_dialog())
  assert(illegal == StrFormat('%s|Resting here is illegal.|1 hours|Wait|Cancel', date), illegal)

  Player.noSleep, Player.health = false, 50
  local healed = texts(load(nil).wait_dialog())
  assert(healed == StrFormat('%s|Rest a while|1 hours|Rest|Cancel', date), healed)

  Player.health = 20
  local hurt = texts(load(nil).wait_dialog())
  assert(hurt == StrFormat('%s|Rest a while|1 hours|Until Healed|Rest|Cancel', date), hurt)

  Player.health = 50
end

local function testRealMetricsBuildEveryReconstruction()
  local reconstructions = load(nil)
  local metrics = require 'scripts.h3.parity.vanillaMetrics'

  local textInput = reconstructions.text_input()
  local declared = metrics.layouts.text_input.widgets[1].position
  assert(same(textInput.props.size, declared[3], declared[4]))
  assert(texts(textInput) == 'Name|Nerevar|OK', texts(textInput))

  assert(
    texts(reconstructions.count_window()) == 'Take|Ash Yam|5|OK|Cancel',
    texts(reconstructions.count_window())
  )
  assert(texts(reconstructions.confirmation_dialog()) == 'Quit the game?|Yes|No')
  reconstructions.infobox()
  reconstructions.interactive_messagebox(Entry.interactive_messagebox)
  reconstructions.messagebox(Entry.messagebox)
  reconstructions.wait_dialog()
end

-- The first layout under a root, in drawing order, that a test picks out.
local function find(layout, wanted)
  local found
  each(layout, function(node)
    if not found and wanted(node) then found = node end
  end)
  return found
end

local function count(layout, wanted)
  local total = 0
  each(layout, function(node)
    if wanted(node) then total = total + 1 end
  end)
  return total
end

local function isIcon(path)
  return function(node)
    local resource = node.props and node.props.resource
    return type(resource) == 'table' and resource.path == path
  end
end

local function resetWorld()
  World.spells, World.carried, World.worn, World.effects, World.basket = {}, {}, {}, {}, {}
  World.sign, World.weapon, World.selectedSpell, World.clerkTrades = nil, nil, nil, nil
  World.near = { basket = { recordId = 'basket' }, clerk = { recordId = 'clerk' } }
end

local function item(kind, recordId, amount)
  return { count = amount or 1, recordId = recordId, type = World.types[kind] }
end

local function testWindowsOpenWhereTheSettingsPutThem()
  resetWorld()
  local reconstructions = load(nil)

  -- [Windows] in settings-default.cfg, times a 1920x1080 screen, in whole pixels.
  local stats = reconstructions.stats_window()
  assert(same(stats.props.position, 28, 16) and same(stats.props.size, 820, 486))
  assert(stats.layer == 'Windows')

  local inventory = reconstructions.inventory_window()
  assert(same(inventory.props.position, 28, 583) and same(inventory.props.size, 864, 410))

  local spells = reconstructions.spell_window()
  assert(same(spells.props.position, 1209, 421) and same(spells.props.size, 691, 550))

  local container = reconstructions.container_window { opens = { target = 'basket' } }
  assert(same(container.props.position, 940, 583) and same(container.props.size, 748, 410))

  local dialogue = reconstructions.dialogue_window { opens = { target = 'clerk' } }
  assert(same(dialogue.props.position, 288, 540) and same(dialogue.props.size, 1344, 486))
end

local function testStatsWindowListsThePlayer()
  resetWorld()
  local reconstructions = load(nil)

  -- Values are whole numbers, skills go by the class, and a player with no sign has no group
  -- for one.
  local expected = table.concat({
    'Nerevar|Health|50/50|Magicka|40/40|Fatigue|180/200|Level|3|Race|Dark Elf|Class|Acrobat',
    'Strength|30|Luck|41|Major Skills|Acrobatics|5|Minor Skills|Sneak|12',
    'Misc Skills|Block|5|Unarmored|5|Reputation|0|Bounty|40',
  }, '|')
  assert(texts(reconstructions.stats_window()) == expected, texts(reconstructions.stats_window()))

  World.sign = 'lady'
  local signed = texts(reconstructions.stats_window())
  assert(signed:find('|Unarmored|5|Birthsign|The Lady|Reputation|0', 1, true), signed)
end

local function testStatsWindowSharesItsWidthBetweenTwoPanes()
  resetWorld()
  local reconstructions = load(nil)
  local stats = reconstructions.stats_window()

  -- StatsWindow::onWindowResize: 44 and 56 hundredths of the 820 pixel window, as whole pixels.
  local left = find(stats, function(node) return node.props and same(node.props.size, 360, 486) end)
  local right = find(
    stats,
    function(node) return node.props and same(node.props.size, 459, 486) end
  )
  assert(left and same(left.props.position, 0, 0))
  assert(right and same(right.props.position, 360, 0))
end

local function testInventoryWindowShowsWhatThePlayerCarries()
  resetWorld()
  local shirt, yams, gold =
    item('Clothing', 'shirt'),
    item('Ingredient', 'ingred_ash_yam_01', 5),
    item('Miscellaneous', 'gold', 31)
  World.carried = { gold, yams, shirt }
  World.worn = { [shirt] = true }
  local reconstructions = load(nil)
  local inventory = reconstructions.inventory_window()

  -- Encumbrance rounds up and capacity down; an unarmoured body rates its unarmored skill.
  assert(
    texts(inventory) == 'Hand-to-hand|10/150|Armor: 0|5|31|All|Weapon|Apparel|Magic|Misc|',
    texts(inventory)
  )

  -- SortFilterItemModel: what is worn first, then by kind. Items fill a column of 42 pixel
  -- cells before the next begins.
  local icons = {}
  each(inventory, function(node)
    local resource = node.props and node.props.resource
    if type(resource) == 'table' and resource.path:find '^icons/' then
      icons[#icons + 1] = resource.path
    end
  end)
  assert(
    table.concat(icons, ' ') == 'icons/shirt.dds icons/yam.dds icons/gold.dds',
    table.concat(icons, ' ')
  )

  World.weapon = item('Weapon', 'sparksword')
  assert(texts(reconstructions.inventory_window()):find '^Spark Sword|')
end

local function testItemsFillColumnsOfWholeCells()
  resetWorld()
  for index = 1, 9 do
    World.basket[index] = item('Ingredient', 'ingred_bread', index)
  end
  local reconstructions = load(nil)
  local container = reconstructions.container_window { opens = { target = 'basket' } }

  -- The 748x410 window leaves its item view 328 pixels of height: seven cells of 42.
  local places = {}
  each(container, function(node)
    local position = node.props and node.props.position
    if position and node.props.size and same(node.props.size, 42, 42) then
      places[#places + 1] = StrFormat('%d,%d', position.x, position.y)
    end
  end)
  assert(
    table.concat(places, ' ') == '0,0 0,42 0,84 0,126 0,168 0,210 0,252 42,0 42,42',
    table.concat(places, ' ')
  )
  -- A single item shows no count; equal names keep no order of their own.
  local counts = {}
  for shown in texts(container):gmatch '%d+' do
    counts[#counts + 1] = tonumber(shown)
  end
  table.sort(counts)
  assert(table.concat(counts, ' ') == '2 3 4 5 6 7 8 9', texts(container))
end

local function testSpellWindowGroupsWhatThePlayerCanCast()
  resetWorld()
  local reconstructions = load(nil)
  assert(
    texts(reconstructions.spell_window()) == 'None|Delete',
    texts(reconstructions.spell_window())
  )

  local ward = { cost = 12, name = 'Ward', type = 0 }
  World.spells = {
    ward,
    { cost = 0, name = 'Guardian', type = 5 },
    { cost = 5, name = 'Ash Feet', type = 0 },
    { cost = 0, name = 'A Disease', type = 2 },
  }
  World.carried = { item('Weapon', 'sparksword') }
  World.selectedSpell = ward
  World.effects = { { id = 'shield' }, { id = 'shield' } }

  local spells = reconstructions.spell_window()
  assert(texts(spells) == table.concat({
    'Ward|Powers|Guardian|Spells|Cost/Chance|Ash Feet|5|Ward|12',
    'Magic Items|Cost/Charge|Spark Sword|5/12|Delete',
  }, '|'), texts(spells))
  -- One icon for an effect, however many spells give it.
  assert(count(spells, isIcon 'icons/shield.dds') == 1)
end

local function testDialogueWindowListsWhatTheActorOffers()
  resetWorld()
  local reconstructions = load(nil)
  local dialogue = reconstructions.dialogue_window { opens = { target = 'clerk' } }
  assert(texts(dialogue) == 'Clerk|40/100|Persuasion|Training|Goodbye', texts(dialogue))

  World.clerkTrades = true
  dialogue = reconstructions.dialogue_window { opens = { target = 'clerk' } }
  assert(texts(dialogue) == 'Clerk|40/100|Persuasion|Barter|Training|Goodbye', texts(dialogue))
end

local function testAWindowNeedsItsObject()
  resetWorld()
  World.near = {}
  local reconstructions = load(nil)
  local built, problem = pcall(reconstructions.container_window, { opens = { target = 'basket' } })
  assert(not built and tostring(problem):find('no basket is near the player', 1, true), problem)
end

testTwelveReconstructions()
testCountWindowFollowsTheMetrics()
testTextInputKeepsItsDeclaredGeometry()
testMessageBoxFollowsTheMetrics()
testDialogsUseTheirTexts()
testRestWindowFollowsThePlayer()
testRealMetricsBuildEveryReconstruction()
testWindowsOpenWhereTheSettingsPutThem()
testStatsWindowListsThePlayer()
testStatsWindowSharesItsWidthBetweenTwoPanes()
testInventoryWindowShowsWhatThePlayerCarries()
testItemsFillColumnsOfWholeCells()
testSpellWindowGroupsWhatThePlayerCanCast()
testDialogueWindowListsWhatTheActorOffers()
testAWindowNeedsItsObject()

print 'H3UI parity reconstruction tests passed'
