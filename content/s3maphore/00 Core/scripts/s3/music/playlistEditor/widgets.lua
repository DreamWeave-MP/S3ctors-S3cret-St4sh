---@module 'doc.s3maphoreTypes'
---@omw-context player

---The pieces every page of the playlist editor is laid out with. Each line has the same height, so a
---page can scroll as a list.

local util = require 'openmw.util'

local TableInsert = table.insert

local UtilVector2 = util.vector2

local Gap, IndentWidth, LineHeight = 6, 18, 26
local FieldPadding = 3

local Widgets = {
  Gap = Gap,
  LineHeight = LineHeight,
  -- What a scroll bar takes from the width of what it scrolls.
  ScrollBarSpace = 20,
}

---@param ui H3UI.Scope
---@param options S3maphorePlaylistEditorLineOptions
---@return openmw.ui.Layout
function Widgets.line(ui, options)
  local children = options.children
  local depth = options.depth or 0
  if depth > 0 then
    TableInsert(children, 1, ui.spacer { width = depth * IndentWidth, height = 1 })
  end

  return ui.row {
    name = options.name,
    props = {
      autoSize = false,
      size = UtilVector2(options.width, LineHeight),
      arrange = require('openmw.ui').ALIGNMENT.Center,
    },
    gap = Gap,
    children = children,
  }
end

---Text cut off at a width, so a long name cannot push what follows it off the line.
---@param ui H3UI.Scope
---@param text string
---@param width number
---@param tone? string
---@return openmw.ui.Layout
function Widgets.clipped(ui, text, width, tone)
  return ui.column {
    props = {
      autoSize = false,
      size = UtilVector2(width, LineHeight),
      align = require('openmw.ui').ALIGNMENT.Center,
    },
    children = { ui.text { text = text, tone = tone } },
  }
end

---A small button. One that is not enabled is dimmed, does nothing and is passed over by focus.
---@param ui H3UI.Scope
---@param options S3maphorePlaylistEditorActionOptions
---@return openmw.ui.Layout
function Widgets.action(ui, options)
  local enabled = options.enabled ~= false
  return ui.button {
    name = options.name,
    label = options.label,
    labelProps = not enabled and { alpha = 0.4 } or nil,
    tone = enabled and options.tone or not enabled and 'muted' or nil,
    disabled = not enabled,
    ---@return boolean
    onActivate = enabled and function()
      options.onActivate()
      return true
    end or nil,
  }
end

---A framed text field, and beside it the reason what was typed cannot be used. The reason has an
---Element of its own: redrawing the field's would put the caret back at the end while typing.
---@param ui H3UI.Scope
---@param options S3maphorePlaylistEditorTextFieldOptions
---@return openmw.ui.Layout field
---@return openmw.ui.Element problem
function Widgets.textField(ui, options)
  local message
  local problem, problemUi = ui.isolate(
    ---@param scope H3UI.Scope
    ---@return openmw.ui.Layout
    function(scope)
      message = scope.text { text = options.problem or '', tone = 'negative' }
      return scope.column {
        props = {
          autoSize = false,
          size = UtilVector2(options.problemWidth, LineHeight),
          align = require('openmw.ui').ALIGNMENT.Center,
        },
        children = { message },
      }
    end
  )

  local field = ui.box {
    name = options.name,
    padding = FieldPadding,
    props = { size = UtilVector2(options.width, LineHeight) },
    children = {
      ui.textInput {
        name = 'input',
        text = options.value,
        props = {
          autoSize = false,
          size = UtilVector2(options.width - 2 * FieldPadding, LineHeight - 2 * FieldPadding),
        },
        ---@param value string
        ---@return nil
        onChange = function(value)
          local reason = options.onChange(value) or ''
          if message.props.text == reason then return end
          message.props.text = reason
          problemUi.invalidate()
        end,
      },
    },
  }

  return field, problem
end

return Widgets
