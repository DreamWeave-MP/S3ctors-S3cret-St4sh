---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_parity_theme%.lua$' or '.'

package.path = StrFormat('%s/content/h3lp_yours3lf/?.lua;%s', root, package.path)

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
    texture = function(value) return value end,
  }
end
package.preload['openmw.util'] = function()
  return {
    color = {
      rgb = function(red, green, blue) return { red, green, blue } end,
      rgba = function(red, green, blue, alpha) return { red, green, blue, alpha } end,
    },
    vector2 = function(x, y) return { x = x, y = y } end,
    vector4 = function(x, y, z, w) return { x = x, y = y, z = z, w = w } end,
  }
end
package.preload['scripts.omw.mwui.constants'] = function()
  return { padding = 2, border = 2, thickBorder = 4, whiteTexture = { path = 'white' } }
end

local chromeAssets = require 'scripts.h3.ui.themes.chromeAssets'
local metrics = require 'scripts.h3.parity.vanillaMetrics'
local morrowind = require 'scripts.h3.ui.themes.morrowind'

-- The components read the theme through the appearance module, which has no themes outside the
-- game. This one answers from the Morrowind theme itself.
package.preload['scripts.h3.ui.appearance'] = function()
  local chrome = require 'scripts.h3.ui.chrome'
  local tokens = morrowind.tokens
  local theme = { chrome = function() return morrowind.chrome end }
  return {
    chrome = function(path) return chrome.resolve(theme, path) end,
    token = function(path)
      local group, name = path:match '^(%a+)%.(%a+)$'
      if group == 'transparency' then return 1 end
      return tokens[group][name]
    end,
  }
end

local Skins = metrics.skins
local Frame = chromeAssets.morrowind.frame

---@param skinName string
---@param childSkin string
---@return integer[] offset The child's left, top, width and height in its skin.
local function childOffset(skinName, childSkin)
  local children = Skins[skinName].children
  for index = 1, #children do
    local child = children[index]
    if child.skin == childSkin then return child.offset end
  end

  error(StrFormat('%s has no %s', skinName, childSkin))
end

---@param skinName string
---@return integer[] offset The text's left, top, width and height in its skin.
local function textOffset(skinName) return Skins[skinName].basis[1].offset end

-- MW_Dialog, openmw_windows.skin.xml: four-pixel borders around the client area.
local function testThickFrameIsTheDialogBorder()
  local top, left = childOffset('MW_Dialog', 'DB_T'), childOffset('MW_Dialog', 'DB_L')
  assert(top[4] == left[3])
  assert(Frame.thick.thickness == top[4])
  assert(morrowind.tokens.border.thick == top[4])

  local client = childOffset('MW_Dialog', 'BlackBG')
  assert(client[1] == Frame.thick.thickness and client[2] == Frame.thick.thickness)
end

-- MW_Box, openmw_box.skin.xml: the two-pixel border of an edit box, a message box and the HUD.
local function testThinFrameIsTheBoxBorder()
  local top, left = childOffset('MW_Box', 'IB_T'), childOffset('MW_Box', 'IB_L')
  assert(top[4] == left[3])
  assert(Frame.thin.thickness == top[4])
  assert(morrowind.tokens.border.normal == top[4])
end

-- MW_Button, openmw_button.skin.xml: a 136x24 skin with four-pixel borders.
local function testButtonFrameIsTheButtonSkin()
  local size = Skins.MW_Button.size
  assert(Frame.button.size.x == size[1] and Frame.button.size.y == size[2])
  assert(Frame.button.thickness == childOffset('MW_Button', 'BTN_Top')[4])
  assert(Frame.button.thickness == childOffset('MW_Button', 'BTN_Left')[3])
end

-- MW_Button keeps 24 - 16 pixels above and below its text, which is one line of the default
-- font. AutoSizedButton::getRequestedSize (components/widgets/box.cpp) asks for the same 8 and,
-- across, for the text plus 24.
local function testButtonPadsItsLabelLikeTheSkin()
  local skin = Skins.MW_Button
  local text = textOffset 'MW_Button'
  assert(morrowind.tokens.textSize.normal == text[4])

  local button = require 'scripts.h3.components.button' { label = 'OK' }
  local padding = button.content[1].template.content[1].props.size
  assert(2 * padding.y == skin.size[2] - text[4])
  assert(2 * padding.x == 24)
end

-- SandText and the other text skins are one 16-pixel line of the default font.
local function testTextIsTheDefaultFontSize()
  assert(morrowind.tokens.textSize.normal == Skins.SandText.size[2])
  assert(morrowind.tokens.textSize.normal == textOffset('SandText')[4])
end

testThickFrameIsTheDialogBorder()
testThinFrameIsTheBoxBorder()
testButtonFrameIsTheButtonSkin()
testButtonPadsItsLabelLikeTheSkin()
testTextIsTheDefaultFontSize()

print 'H3UI parity theme tests passed'
