---@module 'doc.s3maphoreTypes'
---@omw-context player

---The fields for what something is called and who made it, in a card.

local Text = require 'scripts.s3.music.text'
local Widgets = require 'scripts.s3.music.playlistEditor.widgets'

local MathMin, StrFormat, StrMatch, ToNumber, ToString =
  math.min, string.format, string.match, tonumber, tostring

local LabelWidth, WidestField, YearWidth = 120, 460, 90
local BoxLines = 5

local Labels = {
  album = Text 'DetailAlbum',
  artist = Text 'DetailArtist',
  composer = Text 'DetailComposer',
  description = Text 'DetailDescription',
  title = Text 'DetailTitle',
  year = Text 'DetailYear',
}

---@param field string
---@param text string
---@return string|number|nil value Nil for a field that is left empty.
---@return string? problem
local function parse(field, text)
  local trimmed = StrMatch(text, '^%s*(.-)%s*$')
  if trimmed == '' then return end
  if field ~= 'year' then return trimmed end

  local year = ToNumber(trimmed)
  if not year or year % 1 ~= 0 or year < 1 or year > 9999 then return nil, Text 'ProblemYear' end
  return year
end

---@param ui H3UI.Scope
---@param sheet S3maphorePlaylistEditorSheet
---@param options S3maphorePlaylistEditorDetailFieldsOptions
---@return nil
return function(ui, sheet, options)
  local context, details = options.context, options.details
  local textSize = Widgets.textSize(ui)

  sheet.open()
  for index = 1, #options.fields do
    local field = options.fields[index]
    local isBox = field == 'description'
    local room = sheet.width() - LabelWidth - Widgets.Gap
    local width = field == 'year' and YearWidth or MathMin(room, WidestField)
    local height = isBox and BoxLines * textSize + Widgets.Gap or nil
    local key = StrFormat('detail_%s', field)

    ---@param text string
    ---@return string?
    local function onChange(text)
      local value, problem = parse(field, text)
      if value == nil and not problem and field == 'title' and options.needsTitle then
        problem = Text 'ProblemNoName'
      end
      if not problem then details[field] = value end
      context.session.setInvalid(key, problem)
      context.changed()
      return problem
    end

    local input, problem = Widgets.textField(ui, {
      name = field,
      value = details[field] == nil and '' or ToString(details[field]),
      width = width,
      height = height,
      multiline = isBox,
      problemWidth = room - width - Widgets.Gap,
      onChange = onChange,
    })
    -- What is wrong with a year goes beside it. The header says the rest.
    sheet.line(StrFormat('%sLine', field), {
      Widgets.clipped(ui, Labels[field], LabelWidth),
      input,
      field == 'year' and problem or nil,
    }, false, height)
  end
  sheet.close()
end
