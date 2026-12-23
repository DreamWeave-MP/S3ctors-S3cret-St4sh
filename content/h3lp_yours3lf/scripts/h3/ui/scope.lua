---@omw-context menu|player

local constructors = require 'scripts.h3.ui.constructors'
local focus = require 'scripts.h3.ui.focus'
local merge = require 'scripts.h3.ui.merge'
local mutation = require 'scripts.h3.ui.mutation'
local scrollBody = require 'scripts.h3.components.scrollBody'
local specModule = require 'scripts.h3.ui.spec'
local token = require 'scripts.h3.ui.token'
local ui = require 'openmw.ui'
local updateQueue = require 'scripts.h3.ui.updateQueue'

local Assert, Error, Next, StrFormat, TableRemove, ToString, Type =
  assert, error, next, string.format, table.remove, tostring, type

---@param options? H3UI.ScopeOptions
---@param environment H3UI.Environment
---@param inheritedRecipes? table<string, H3UI.Recipe>
---@param inheritedResolveTheme? fun(): H3UI.Theme
---@param isChildScope? boolean
---@param removeFromParent? fun()
---@return H3UI.Scope
local function new(
  options,
  environment,
  inheritedRecipes,
  inheritedResolveTheme,
  isChildScope,
  removeFromParent
)
  options = options or {}

  Assert(merge.isPlainTable(options), 'H3 UI scope options must be a plain table')

  if options.invalidate ~= nil then
    Assert(Type(options.invalidate) == 'function', 'H3 UI invalidate must be a function')
  end

  if options.element ~= nil then
    Assert(Type(options.element) == 'function', 'H3 UI element must be a function')
  end

  local invalidate = options.invalidate
  if not invalidate and options.element then
    local updateRequest = {
      pending = false,
      resolveElement = options.element,
    }
    ---@return nil
    invalidate = function() updateQueue.queue(updateRequest) end
  end

  -- A redraw may have replaced the layout focus sits on; the focus manager looks again next frame.
  local focusManager = environment.focus
  if invalidate and focusManager then
    local redraw = invalidate
    ---@return nil
    invalidate = function()
      focusManager.touch()
      return redraw()
    end
  end

  local recipes = inheritedRecipes or environment.recipes
  if options.recipes ~= nil then
    Assert(merge.isPlainTable(options.recipes), 'H3 UI scope recipes must be a plain table')

    recipes = merge.shallowCopy(recipes)

    for name, recipe in Next, options.recipes do
      Assert(Type(name) == 'string' and name ~= '', 'H3 UI recipe name must be a string')

      if Type(recipe) ~= 'function' then
        Error(StrFormat('H3 UI recipe must be a function: %s', ToString(name)))
      end

      recipes[name] = recipe
    end
  end

  local childScopes = {}
  local destroyed = false
  local ownSurfaces = {}
  local scope = {
    _isChildScope = isChildScope == true,
    invalidate = invalidate,
    recipes = recipes,
    resolveTheme = inheritedResolveTheme or environment.resolveTheme,
  }

  local function removeChild(child)
    for index = #childScopes, 1, -1 do
      if childScopes[index] == child then
        TableRemove(childScopes, index)
        return
      end
    end
  end

  ---Build a component by dynamic name. Prefer the named constructors such as `ui.button` in normal code.
  ---@param name string
  ---@param spec? table
  ---@return openmw.ui.Layout
  function scope.component(name, spec)
    Assert(Type(name) == 'string' and name ~= '', 'H3 UI component name must be a string')
    return environment.resolver.component(scope, name, spec or {})
  end

  ---Build a recipe by dynamic name. Prefer named recipe constructors such as `ui.settings` in normal code.
  ---@param name string
  ---@param spec? table
  ---@return openmw.ui.Layout
  function scope.recipe(name, spec)
    Assert(Type(name) == 'string' and name ~= '', 'H3 UI recipe name must be a string')
    return environment.resolver.recipe(scope, name, spec or {})
  end

  local portableScope
  ---@param spec H3UI.Spec|H3UI.Document
  ---@return table
  function scope.explain(spec) return environment.resolver.explain(scope, spec) end
  ---@param spec H3UI.Spec|H3UI.Document
  ---@return openmw.ui.Layout
  function scope.resolve(spec) return environment.resolver.build(scope, spec) end
  ---@return H3UI.SpecScope
  function scope.spec()
    if not portableScope then
      portableScope = specModule.newScope(environment.publicComponents, recipes)
    end
    return portableScope
  end
  ---@param path string
  ---@return H3UI.TokenReference
  function scope.token(path) return token.ref(path) end

  ---Replace a mounted layout's content with fresh child layouts and invalidate the owning scope.
  ---Allocates one Content object. The layout keeps its identity; child layouts are rebuilt by the
  ---caller. Removed layouts leave the rendered subtree on update; explicitly supplied Elements
  ---remain caller-owned. Safe to call from event handlers, including handlers on widgets outside
  ---the replaced subtree.
  ---@param layout openmw.ui.Layout Mounted layout whose content is replaced.
  ---@param children openmw.ui.LayoutOrElement[] Fresh child layouts.
  ---@return nil
  function scope.setChildren(layout, children)
    Assert(Type(layout) == 'table', 'H3 UI setChildren layout must be a table')
    mutation.setChildren(environment.registry.contentTarget(layout), children, scope.invalidate)
  end

  ---The controls that can take focus under a layout, in the order focus visits them.
  ---@param root? openmw.ui.Layout Defaults to the layout of this scope's Element.
  ---@return openmw.ui.Layout[]
  function scope.focusOrder(root)
    if not root then
      local element = options.element and options.element()
      root = element and element.layout
    end
    Assert(Type(root) == 'table', 'H3 UI focusOrder requires a layout or a mounted Element')

    local entries = focus.collect(root, environment.registry)
    local layouts = {}
    for index = 1, #entries do
      layouts[index] = entries[index].layout
    end
    return layouts
  end

  ---A handle on this scope's mounted Element as a surface focus can move on.
  ---@param surfaceOptions? H3UI.FocusSurfaceOptions
  ---@return H3UI.Surface
  function scope.surface(surfaceOptions)
    Assert(focusManager, 'H3 UI focus is not available in this environment')
    Assert(
      surfaceOptions == nil or Type(surfaceOptions) == 'table',
      'H3 UI surface options must be a table'
    )
    Assert(options.element, 'H3 UI surface requires a scope with an element')

    local given = surfaceOptions or {}
    local surface = focusManager.surface(function()
      local element = options.element()
      return element and element.layout or nil
    end, given.onCancel, given.onIntent, given.onPress, given.onFocus)

    ownSurfaces[#ownSurfaces + 1] = surface
    focusManager.open(surface)

    local handle = {}

    ---Bring the surface to the top, so it receives intents.
    ---@return nil
    function handle.open()
      Assert(not destroyed, 'H3 UI surface belongs to a destroyed scope')
      focusManager.open(surface)
    end

    ---Stop receiving intents. The surface opened before this one receives them again.
    ---@return nil
    function handle.close() focusManager.close(surface) end

    ---@return boolean
    function handle.isOpen() return focusManager.isOpen(surface) end

    ---@return boolean
    function handle.isTop() return focusManager.top() == surface end

    ---Find the focused control again now. For a surface whose layout was replaced by hand; a
    ---scope's own redraws do this by themselves.
    ---@return nil
    function handle.refresh() focusManager.refresh(surface) end

    ---@param intent H3UI.FocusIntent
    ---@return boolean handled
    function handle.intent(intent) return focusManager.intent(surface, intent) end

    ---@param layout? openmw.ui.Layout
    ---@return boolean found
    function handle.focus(layout) return focusManager.focus(surface, layout) end

    ---@return openmw.ui.Layout?
    function handle.focused() return focusManager.focused(surface) end

    return handle
  end

  ---The handle for reading and moving a mounted scroll container.
  ---@param layout openmw.ui.Layout Layout returned by `scroll`, or by a collection that scrolls.
  ---@return H3.CollectionScroller
  function scope.scroller(layout)
    local controller = environment.registry.controller(layout) or scrollBody.shared(layout)
    Assert(controller, 'H3 UI scroller target is not a scroll layout')
    return controller
  end

  ---Patch a retained component slot and invalidate its owning scope.
  ---@param layout openmw.ui.Layout H3 component layout returned by this scope or one of its children.
  ---@param styles table<string, H3UI.Style> Slot styles containing props or external values.
  ---@return nil
  function scope.patch(layout, styles) environment.registry.patch(layout, styles) end

  ---Change a selectable component's retained selected state and invalidate this scope.
  ---@param layout openmw.ui.Layout H3 selectable component layout.
  ---@param selected boolean
  ---@return nil
  function scope.setSelected(layout, selected) environment.registry.setSelected(layout, selected) end

  ---Destroy Elements created by this scope and its child scopes.
  ---@return nil
  function scope.destroy()
    if destroyed then return end

    destroyed = true

    for index = 1, #ownSurfaces do
      focusManager --[[@as H3UI.FocusManager]].close(ownSurfaces[index])
    end
    ownSurfaces = {}

    if removeFromParent then
      removeFromParent()
      removeFromParent = nil
    end

    for index = #childScopes, 1, -1 do
      childScopes[index].destroy()
    end

    childScopes = {}

    if not options._ownsElement or not options.element then return end

    local element = options.element()
    if element then element:destroy() end
  end

  ---Create a child scope sharing this scope's theme, recipes, and tokens while owning a
  ---separate invalidation target. Local recipes are inherited and may be overridden. Caller-supplied
  ---Elements remain caller-owned. A child scope may instead own a nested Element when its
  ---`_ownsElement` option is true; OpenMW detaches nested Elements rather than destroying them.
  ---@param childOptions? H3UI.ScopeOptions
  ---@return H3UI.Scope
  function scope.child(childOptions)
    childOptions = childOptions or {}

    Assert(merge.isPlainTable(childOptions), 'H3 UI child scope options must be a plain table')

    local child
    child = new({
      invalidate = childOptions.invalidate,
      element = childOptions.element,
      recipes = childOptions.recipes,
      _ownsElement = childOptions._ownsElement,
    }, environment, scope.recipes, scope.resolveTheme, true, function() removeChild(child) end)

    childScopes[#childScopes + 1] = child

    return child
  end

  ---Build a subtree in a nested Element of its own, so that what redraws inside it leaves the rest
  ---of the surface alone, and the other way round. The new child scope owns the Element and destroys
  ---it with this scope, so this scope must itself be a child: something has to call its `destroy`.
  ---@param build fun(inner: H3UI.Scope): openmw.ui.Layout Receives the child scope to build with.
  ---@return openmw.ui.Element element Place it among a layout's children.
  ---@return H3UI.Scope inner
  function scope.isolate(build)
    Assert(Type(build) == 'function', 'H3 UI isolate requires a build function')
    Assert(scope._isChildScope, 'H3 UI isolate requires a child scope; call scope.child()')

    local element
    local inner = scope.child {
      element = function() return element end,
      _ownsElement = true,
    }
    element = ui.create(build(inner))

    return element, inner
  end

  constructors(
    scope,
    environment.publicComponents,
    recipes,
    ---@param name string
    ---@param spec table
    ---@return openmw.ui.Layout
    function(name, spec) return scope.component(name, spec) end,
    ---@param name string
    ---@param spec table
    ---@return openmw.ui.Layout
    function(name, spec) return scope.recipe(name, spec) end
  )

  return scope
end

return new
