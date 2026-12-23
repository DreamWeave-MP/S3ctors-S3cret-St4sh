---@module 'doc.s3maphoreTypes'
---@omw-context player

---What went wrong while the playlist files were read. A file with a problem is skipped, and the
---editor explains it.

local StrFormat, StrGsub, StrMatch, ToString, print =
  string.format, string.gsub, string.match, tostring, print

local LoadProblems = {}

---@type S3maphoreLoadProblem[]
local problems = {}

---@type string?
local fileInUse

---An error without the place in S3maphore it was raised from.
---@param failure any
---@return string
local function message(failure)
  local text = ToString(failure)
  -- A file is loaded as a chunk with a name of its own, and what follows the line is the reason.
  return (
    StrGsub(
      StrMatch(text, '^[^\n]-:%d+: ([^\n]+)') or StrMatch(text, '^[^\n]*') or text,
      '%s+$',
      ''
    )
  )
end

---The line of the playlist file an error names, if it names one.
---@param failure any
---@return string?
local function lineOf(failure) return StrMatch(ToString(failure), '^[^\n]-:(%d+): ') end

---@param file string
---@param reason string What is wrong, for a player to read.
---@param failure? any The error, for whoever wrote the file.
---@return nil
function LoadProblems.add(file, reason, failure)
  problems[#problems + 1] =
    { detail = failure ~= nil and message(failure) or nil, file = file, reason = reason }
  print(
    StrFormat(
      '[ S3MAPHORE ]: Skipped a problem in %s: %s%s',
      file,
      reason,
      failure ~= nil and StrFormat('\n%s', ToString(failure)) or ''
    )
  )
end

---Say which file is taken into use, for what turns out to be odd about it. Nil when it is done.
---@param file? string
---@return nil
function LoadProblems.using(file) fileInUse = file end

---Something odd about the file in use, which does not keep it from being used. Outside of a file, as
---when a playlist is edited, it is up to the editor to say so.
---@param reason string
---@return nil
function LoadProblems.remark(reason)
  if not fileInUse then return end
  for index = 1, #problems do
    if problems[index].file == fileInUse and problems[index].reason == reason then return end
  end
  LoadProblems.add(fileInUse, reason)
end

---@return S3maphoreLoadProblem[]
function LoadProblems.all() return problems end

LoadProblems.lineOf = lineOf

return LoadProblems
