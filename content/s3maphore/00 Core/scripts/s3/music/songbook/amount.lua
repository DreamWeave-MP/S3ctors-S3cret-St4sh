---@module 'doc.s3maphoreTypes'
---@omw-context none

---Numbers and ranges as people write them: 5, 10 or more, below 50%, 1 to 14.

local StrFormat, StrGsub, StrLower, StrMatch, StrSub, ToNumber =
  string.format, string.gsub, string.lower, string.match, string.sub, tonumber

---What comes before or after a number, and which end of the range it says. An open end leaves out the
---number itself. Longer ones are first, since they start with the shorter ones.
---@type { [1]: string, [2]: 'min'|'max'|'both', [3]: boolean? }[]
local Before = {
  { '>=', 'min' },
  { '<=', 'max' },
  { '>', 'min', true },
  { '<', 'max', true },
  { 'at least ', 'min' },
  { 'at most ', 'max' },
  { 'up to ', 'max' },
  { 'from ', 'min' },
  { 'more than ', 'min', true },
  { 'greater than ', 'min', true },
  { 'above ', 'min', true },
  { 'over ', 'min', true },
  { 'less than ', 'max', true },
  { 'fewer than ', 'max', true },
  { 'below ', 'max', true },
  { 'under ', 'max', true },
  { 'exactly ', 'both' },
}
local After = {
  { ' or more', 'min' },
  { ' or higher', 'min' },
  { ' or above', 'min' },
  { ' and up', 'min' },
  { '+', 'min' },
  { ' or less', 'max' },
  { ' or fewer', 'max' },
  { ' or lower', 'max' },
  { ' or below', 'max' },
}

local Amount = {}

---@param text string
---@return number?
---@return boolean? isPercent
local function number(text)
  local digits, percent = StrMatch(text, '^%s*([+-]?%d*%.?%d+)%s*(%%?)%s*$')
  return ToNumber(digits), percent == '%'
end

---@param text string
---@param side 'min'|'max'|'both'
---@param isOpen? boolean
---@return S3maphoreSongbookRange?
local function oneSided(text, side, isOpen)
  local value, isPercent = number(text)
  if not value then return end
  local result = { isPercent = isPercent }
  if side ~= 'max' then
    result.min, result.minOpen = value, isOpen
  end
  if side ~= 'min' then
    result.max, result.maxOpen = value, isOpen
  end
  return result
end

---@param text string
---@return S3maphoreSongbookRange? range Without either end when anything will do.
function Amount.range(text)
  text = StrMatch(StrLower(text), '^%s*(.-)%s*$')
  text = StrGsub(StrGsub(text, '%s*percent', '%%'), '–', '-')
  if text == 'any' then return {} end

  local first, last = StrMatch(text, '^between%s+(.-)%s+and%s+(.+)$')
  if not first then
    first, last = StrMatch(StrGsub(text, '^from%s+', ''), '^(.-)%s+to%s+(.+)$')
  end
  if not first then
    first, last = StrMatch(text, '^([%d.]+%%?)%s*%-%s*([%d.]+%%?)$')
  end
  local least, leastPercent = number(first or '')
  local most, mostPercent = number(last or '')
  if least and most then
    if least > most then return end
    return { isPercent = leastPercent or mostPercent, max = most, min = least }
  end

  for index = 1, #Before do
    local word = Before[index]
    if StrSub(text, 1, #word[1]) == word[1] then
      return oneSided(StrSub(text, #word[1] + 1), word[2], word[3])
    end
  end
  for index = 1, #After do
    local word = After[index]
    if StrSub(text, -#word[1]) == word[1] then
      return oneSided(StrSub(text, 1, -#word[1] - 1), word[2])
    end
  end
  return oneSided(text, 'both')
end

---A range as shares of 1.
---@param range S3maphoreSongbookRange
---@return S3maphoreSongbookRange
function Amount.shares(range)
  -- Without a % sign, 50 can only be a percentage and 0.5 only a share.
  local isPercent = range.isPercent or (range.max or range.min or 0) > 1
  if isPercent then
    range.min, range.max = range.min and range.min / 100, range.max and range.max / 100
  end
  return range
end

---@param value number
---@param isShare? boolean
---@return string
function Amount.written(value, isShare)
  return isShare and StrFormat('%.14g%%', value * 100) or StrFormat('%.14g', value)
end

---@param range { min?: number, max?: number }
---@param isShare? boolean
---@return string
function Amount.writtenRange(range, isShare)
  local least = range.min and Amount.written(range.min, isShare)
  local most = range.max and Amount.written(range.max, isShare)
  if least and least == most then return least end
  if least and most then return StrFormat('%s to %s', least, most) end
  if least then return StrFormat('%s or more', least) end
  if most then return StrFormat('%s or less', most) end
  return 'any'
end

return Amount
