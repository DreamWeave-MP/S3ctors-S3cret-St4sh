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

return {
  get = get,
  set = set,
}
