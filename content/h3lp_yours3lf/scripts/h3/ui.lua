---@omw-context menu|player
---@module 'scripts.h3.ui'

local ui = require 'openmw.ui'

local MorrowindSpec = require 'scripts.h3.ui.themes.morrowind'
local StarwindSpec = require 'scripts.h3.ui.themes.starwind'

local appearance = require 'scripts.h3.ui.appearance'
local builtinRecipes = require 'scripts.h3.ui.recipes.init'
local chrome = require 'scripts.h3.ui.chrome'
local componentDefinitions = require 'scripts.h3.ui.components'
local constants = require 'scripts.h3.ui.constants'
local newFocusManager = require 'scripts.h3.ui.focusManager'
local newRegistry = require 'scripts.h3.ui.registry'
local newResolver = require 'scripts.h3.ui.resolver'
local newScope = require 'scripts.h3.ui.scope'
local services = require 'scripts.h3.ui.services'
local settingsDescription = require 'scripts.h3.settingsPage.description'
local specModule = require 'scripts.h3.ui.spec'
local textures = require 'scripts.h3.ui.textures'
local themeModule = require 'scripts.h3.ui.theme'
local token = require 'scripts.h3.ui.token'

local Error, Next, StrFormat = error, next, string.format

local UiLayers = ui.layers

local Registry = newRegistry(componentDefinitions)
local PublicComponents = Registry.publicComponents()

local MorrowindTheme = themeModule.new(MorrowindSpec, Registry)
local StarwindTheme = themeModule.new(StarwindSpec, Registry, MorrowindTheme)

appearance.initialize(Registry, {
  { id = 'morrowind', spec = MorrowindSpec, theme = MorrowindTheme },
  { id = 'starwind', spec = StarwindSpec, theme = StarwindTheme },
})

local Resolver = newResolver(Registry, PublicComponents)

local Focus = newFocusManager(Registry)
services.focus = Focus

local Environment = {
  resolveTheme = appearance.activeTheme,
  recipes = builtinRecipes,
  resolver = Resolver,
  registry = Registry,
  focus = Focus,
  publicComponents = PublicComponents,
}

local H3UI = {
  DOCUMENT_VERSION = specModule.DOCUMENT_VERSION,
  UNSET = constants.UNSET,
}

---@param spec H3UI.ThemeRegistration
---@return nil
function H3UI.registerTheme(spec) return appearance.registerTheme(spec) end

---@param path string
---@return H3UI.TokenReference
function H3UI.token(path) return token.ref(path) end

---Make a texture H3UI can write down later. The engine does not say what a texture was made from.
---@param options openmw.ui.TextureResourceOptions
---@return openmw.ui.TextureResource
function H3UI.texture(options) return textures.create(options) end

---What a texture was made from; nil for one this copy of H3UI did not make.
---@param resource openmw.ui.TextureResource
---@return H3UI.TextureRegion?
function H3UI.textureRegion(resource) return textures.own(resource) end

---@param component string
---@return string[]
function H3UI.slots(component) return Registry.slots(component) end

---@param options H3UI.NineSliceOptions
---@return openmw.ui.Layout
function H3UI.nineSlice(options) return chrome.nineSlice(options) end

---Check a settings group written as data. A mistake in it raises here, naming the field.
---@param description H3UI.SettingsGroupOptions
---@return H3UI.SettingsGroupDescription
function H3UI.describeSettings(description) return settingsDescription.describe(description) end

---@param options? H3UI.ScopeOptions
---@return H3UI.Scope
function H3UI.scope(options) return newScope(options, Environment, nil, nil, false) end

local DefaultScope = newScope(nil, Environment, nil, nil, false)

---@return H3UI.SpecScope
function H3UI.spec() return DefaultScope.spec() end

---@param root H3UI.Spec
---@return H3UI.Document
function H3UI.document(root) return specModule.document(root) end

---@param document H3UI.Document
---@return H3UI.Spec
function H3UI.deserialize(document) return specModule.deserialize(document) end

---@param spec H3UI.Spec|H3UI.Document
---@return openmw.ui.Layout
function H3UI.resolve(spec) return DefaultScope.resolve(spec) end

---Write down what a layout hands the engine, as plain data in the resolved layout format.
---@param layout openmw.ui.LayoutOrElement
---@return H3UI.LayoutDocument
function H3UI.exportLayout(layout)
  local screen = UiLayers[UiLayers.indexOf 'Windows'].size

  return require 'scripts.h3.layout.export'(layout, appearance.currentThemeId(), {
    screen = { screen.x, screen.y },
    textSize = {
      header = appearance.token 'textSize.header',
      normal = appearance.token 'textSize.normal',
    },
    transparency = {
      chrome = appearance.token 'transparency.chrome',
      menu = appearance.token 'transparency.menu',
    },
  })
end

---The JSON of an exported layout. The same layout always gives the same bytes.
---@param document H3UI.LayoutDocument
---@return string
function H3UI.encodeLayout(document) return require 'scripts.h3.layout.encode'(document) end

---@param spec H3UI.Spec|H3UI.Document
---@return table
function H3UI.explain(spec) return DefaultScope.explain(spec) end

H3UI.component = DefaultScope.component
H3UI.recipe = DefaultScope.recipe

for index = 1, #PublicComponents do
  local name = PublicComponents[index]
  local existing = H3UI[name]

  if existing then Error(StrFormat('H3 UI component collides with interface API: %s', name)) end

  H3UI[name] = DefaultScope[name]
end

for name in Next, builtinRecipes do
  local existing = H3UI[name]
  if existing then Error(StrFormat('H3 UI recipe collides with interface API: %s', name)) end

  H3UI[name] = DefaultScope[name]
end

return H3UI
