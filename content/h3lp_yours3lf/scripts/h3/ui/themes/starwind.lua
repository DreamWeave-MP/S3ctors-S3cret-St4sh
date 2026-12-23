---@omw-context menu|player

local util = require 'openmw.util'

local chromeAssets = require 'scripts.h3.ui.themes.chromeAssets'
local textures = require 'scripts.h3.ui.textures'

local ColorRGB = util.color.rgb

---@param red number
---@param green number
---@param blue number
---@return openmw.util.Color
local function rgb(red, green, blue) return ColorRGB(red / 255, green / 255, blue / 255) end

local Normal, NormalHover = rgb(34, 175, 251), rgb(36, 222, 249)

---@type H3UI.ThemeSpec
return {
  name = 'Starwind',
  tokens = {
    color = {
      text = Normal,
      textHover = NormalHover,
      textPressed = Normal,
      active = rgb(128, 255, 245),
      activeHover = rgb(180, 255, 250),
      activePressed = rgb(84, 245, 234),
      disabled = rgb(77, 156, 221),
      disabledHover = rgb(74, 190, 223),
      disabledPressed = rgb(77, 156, 221),
      link = rgb(84, 245, 234),
      linkHover = rgb(114, 254, 254),
      linkPressed = rgb(84, 245, 234),
      journalLink = rgb(84, 245, 234),
      journalLinkHover = rgb(114, 254, 254),
      journalLinkPressed = rgb(84, 245, 234),
      journalTopic = rgb(77, 156, 221),
      journalTopicHover = rgb(74, 190, 223),
      journalTopicPressed = rgb(77, 156, 221),
      answer = rgb(96, 112, 202),
      answerHover = rgb(159, 169, 223),
      answerPressed = rgb(223, 226, 244),
      header = rgb(128, 255, 245),
      notify = rgb(128, 255, 245),
      bigText = Normal,
      bigTextHover = NormalHover,
      bigTextPressed = Normal,
      bigLink = rgb(84, 245, 234),
      bigLinkHover = rgb(114, 254, 254),
      bigLinkPressed = rgb(84, 245, 234),
      bigAnswer = rgb(96, 112, 202),
      bigAnswerHover = rgb(159, 169, 223),
      bigAnswerPressed = rgb(223, 226, 244),
      bigHeader = rgb(128, 255, 245),
      bigNotify = rgb(128, 255, 245),
      background = rgb(13, 0, 33),
      focus = rgb(66, 72, 94),
      health = rgb(172, 57, 57),
      magic = rgb(77, 160, 52),
      fatigue = rgb(255, 216, 23),
      misc = rgb(34, 175, 251),
      weaponFill = rgb(182, 72, 31),
      magicFill = rgb(182, 72, 31),
      positive = rgb(128, 255, 245),
      negative = rgb(172, 57, 57),
      count = Normal,
      accent = Normal,
      chromeBorder = Normal,
    },
    textSize = {
      normal = 16,
      header = 18,
    },
    spacing = {
      padding = 2,
    },
    border = {
      normal = 2,
      thick = 4,
    },
    texture = {
      white = textures.create { path = 'white' },
    },
  },
  chrome = {
    preferredSource = 'theme',
    frame = chromeAssets.starwind.frame,
    caption = chromeAssets.starwind.frame.caption,
    pin = {
      up = chromeAssets.starwind.frame.pinUp,
      down = chromeAssets.starwind.frame.pinDown,
    },
    scroll = chromeAssets.starwind.scroll,
  },
}
