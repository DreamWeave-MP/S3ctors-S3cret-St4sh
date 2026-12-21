---@omw-context menu|player

---What a control does with an intent when the default is not enough.
---@module 'scripts.h3.components.intents'

local SetMetatable = setmetatable

local Handlers = SetMetatable({}, { __mode = 'k' })

---Give a layout a handler for intents delivered while it holds focus. The handler returns true
---when it used the intent. It is passed the layout and must not capture it: a handler that holds
---its own layout would keep the layout alive for as long as the script runs.
---@param layout openmw.ui.Layout
---@param handler fun(intent: H3UI.FocusIntent, layout: openmw.ui.Layout): boolean?
---@return nil
local function set(layout, handler) Handlers[layout] = handler end

---@param layout openmw.ui.Layout
---@return (fun(intent: H3UI.FocusIntent, layout: openmw.ui.Layout): boolean?)?
local function get(layout) return Handlers[layout] end

local Watchers = SetMetatable({}, { __mode = 'k' })

---Have a control told when focus arrives and leaves. For a control that shows focus on a part it
---also restyles itself, where a theme's focused rule would be overwritten. Like a handler, the
---watcher is passed the layout and must not capture it.
---@param layout openmw.ui.Layout
---@param watcher fun(focused: boolean, layout: openmw.ui.Layout): nil
---@return nil
local function watch(layout, watcher) Watchers[layout] = watcher end

---@param layout openmw.ui.Layout
---@param focused boolean
---@return boolean told
local function notify(layout, focused)
  local watcher = Watchers[layout]
  if not watcher then return false end

  watcher(focused, layout)
  return true
end

return {
  get = get,
  notify = notify,
  set = set,
  watch = watch,
}
