---@omw-context menu|player

---Objects one H3 UI script instance shares between its modules. `scripts.h3.ui` fills this in; the
---provider script reads it for its engine handlers.
---@module 'scripts.h3.ui.services'

---@class H3UI.Services
---@field drag? { cancel: fun(): boolean } Abandons the item drag in progress. Filled in by the drag module.
---@field fieldKey? openmw.input.KeyCode The key a text field was given this frame, which is not an intent as well.
---@field focus? H3UI.FocusManager
local services = {}

return services
