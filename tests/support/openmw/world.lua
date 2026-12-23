---@omw-context none

---A small game for the windows that show one: a player, what they carry, and the game's own texts.
---@module 'support.openmw.world'

local userdata = require 'support.openmw.userdata'
local util = require 'support.openmw.util'

local Assert, SetMetatable, Type = assert, setmetatable, type

local GameSettings = {
  fUnarmoredBase1 = 0.10000000149011612,
  fUnarmoredBase2 = 0.06499999761581421,
  sAllTab = 'All',
  sApparelTab = 'Apparel',
  sArmor = 'Armor',
  sBack = 'Back',
  sBarter = 'Barter',
  sBirthSign = 'Sign',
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
  sClassChoiceMenu1 = 'Answer his questions (Generates Class)',
  sClassChoiceMenu2 = 'Give him the info (Pick from Class List)',
  sClassChoiceMenu3 = 'Fill out forms yourself (Create Custom Class)',
  sName = 'Name',
  sNext = 'Next',
  sRest = 'Rest',
  sRestIllegal = 'Resting here is illegal. You\'ll need to find a bed.',
  sRestMenu2 = 'Hours',
  sRestMenu3 = 'REST',
  sTake = 'Take',
  sUntilHealed = 'Until Healed',
  sWait = 'Wait',
}

local Messages = {
  Calendar = { am = 'a.m.', day = 'Day', month3 = 'First Seed', pm = 'p.m.' },
  Interface = {
    Cancel = 'Cancel',
    Close = 'Close',
    No = 'No',
    None = 'None',
    OK = 'OK',
    Yes = 'Yes',
  },
  OMWEngine = { QuitGameConfirmation = 'Quit Morrowind?' },
}

local Noon = (16 * 24 + 14) * 3600

---@param world table
---@return table
local function newTypes(world)
  local function inventory(items)
    return { getAll = function() return items end }
  end

  -- A kind of item: its records by id, and whether an object is one of it.
  local function kind(records)
    local items
    items = {
      objectIsInstance = function(object) return object.type == items end,
      record = function(object)
        local id = Type(object) == 'table' and object.recordId or object
        return Assert(records[id], id)
      end,
    }
    return items
  end

  local types = {
    Actor = {
      EQUIPMENT_SLOT = { CarriedRight = 16 },
      activeEffects = function() return world.effects end,
      getCapacity = function() return 150.5 end,
      getEncumbrance = function() return 9.25 end,
      getEquipment = function() return { [16] = world.weapon } end,
      getSelectedEnchantedItem = function() return nil end,
      getSelectedSpell = function() return world.selectedSpell end,
      hasEquipped = function(_, item) return world.worn[item] == true end,
      inventory = function() return inventory(world.carried) end,
      spells = function() return world.spells end,
      stats = {
        attributes = {
          luck = function() return { modified = 41.9 } end,
          strength = function() return { modified = 30 } end,
        },
        dynamic = {
          fatigue = function() return { base = 200, current = 180, modifier = 0 } end,
          health = function() return { base = 50, current = world.player.health, modifier = 0 } end,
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
        Assert(object.recordId == 'basket')
        return inventory(world.basket)
      end,
      record = function(object)
        Assert(object.recordId == 'basket')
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
          Assert(id == 'acrobat')
          return {
            majorSkills = { 'acrobatics' },
            minorSkills = { 'sneak' },
            name = 'Acrobat',
          }
        end,
      },
      getDisposition = function(actor, player)
        Assert(actor.recordId == 'clerk' and player.object == 'player')
        return 40
      end,
      races = {
        record = function(id)
          Assert(id == 'dark elf')
          return { name = 'Dark Elf' }
        end,
      },
      record = function(object)
        if object.recordId == 'clerk' then
          return { name = 'Clerk', servicesOffered = { Misc = world.clerkTrades, Training = true } }
        end
        Assert(object == 'player' or object.object == 'player')
        return { class = 'acrobat', name = 'Nerevar', race = 'dark elf' }
      end,
      stats = {
        skills = SetMetatable({}, {
          __index = function(_, id)
            return function() return { modified = id == 'sneak' and 12.7 or 5 } end
          end,
        }),
      },
    },
    Player = {
      birthSigns = {
        record = function(id)
          Assert(id == 'lady')
          return { name = 'The Lady' }
        end,
      },
      getBirthSign = function() return world.sign end,
      getCrimeLevel = function() return 40 end,
    },
    Potion = kind {},
    Probe = kind {},
    Repair = kind {},
    Weapon = kind {
      sparksword = { enchant = 'spark', icon = 'icons/sword.dds', name = 'Spark Sword' },
    },
  }

  return types
end

---What the windows about the player and the world read. A test changes it as it goes.
---@return table
local function newState()
  return {
    attributes = { { id = 'strength', name = 'Strength' }, { id = 'luck', name = 'Luck' } },
    skills = {
      { id = 'block', name = 'Block' },
      { id = 'acrobatics', name = 'Acrobatics' },
      { id = 'sneak', name = 'Sneak' },
      { id = 'unarmored', name = 'Unarmored' },
    },
    basket = {},
    carried = {},
    effects = {},
    player = { health = 50, noSleep = false },
    spells = {},
    worn = {},
  }
end

---@return table
local function newWorld()
  local world = newState()
  world.types = newTypes(world)

  world.gmst, world.l10n = GameSettings, Messages

  world.core = {
    getGameTime = function() return Noon end,
    magic = {
      ENCHANTMENT_TYPE = { CastOnce = 0, CastOnUse = 2 },
      SPELL_TYPE = { Power = 5, Spell = 0 },
      effects = { records = { shield = { icon = 'icons/shield.dds' } } },
      enchantments = { records = { spark = { charge = 40, cost = 5, type = 2 } } },
    },
    stats = {
      Attribute = { records = world.attributes },
      Skill = {
        record = function(id)
          for index = 1, #world.skills do
            if world.skills[index].id == id then return world.skills[index] end
          end
        end,
        records = world.skills,
      },
    },
  }

  world.self = userdata.package('openmw.self', {
    cell = {
      hasTag = function(_, tag)
        Assert(tag == 'NoSleep')
        return world.player.noSleep
      end,
    },
    object = 'player',
    recordId = 'player',
    position = util.vector2(0, 0),
  })

  world.calendar = userdata.package('openmw_aux.calendar', {
    formatGameTime = function(format, time)
      Assert(format == '*t' and time == Noon)
      return { day = 17, hour = 14, month = 3 }
    end,
  })

  return world
end

return newWorld
