---@omw-context menu|player

---Objects one H3 UI script instance shares between its modules. `scripts.h3.ui` fills this in; the
---provider script reads it for its engine handlers.
---@module 'scripts.h3.ui.services'

---@class H3UI.Services
---@field focus? H3UI.FocusManager
local services = {}

return services
