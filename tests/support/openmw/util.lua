---@omw-context none

---@module 'support.openmw.util'

local userdata = require 'support.openmw.userdata'

local Error, MathAbs, MathFloor, MathHuge, MathMax, MathMin, MathSqrt, StrFormat, StrGmatch, StrMatch, StrSub, ToNumber, ToString, Type =
  error,
  math.abs,
  math.floor,
  math.huge,
  math.max,
  math.min,
  math.sqrt,
  string.format,
  string.gmatch,
  string.match,
  string.sub,
  tonumber,
  tostring,
  type
local MathFrexp, MathLdexp = math.frexp, math.ldexp

-- The engine keeps vectors and colours as 32-bit floats. Rounds to nearest, ties to even.
---@param value number
---@return number
local function float(value)
  if value == 0 or value ~= value or MathAbs(value) == MathHuge then return value end

  local mantissa, exponent = MathFrexp(value)
  local scaled = mantissa * 16777216
  local whole = MathFloor(scaled)
  local rest = scaled - whole
  if rest > 0.5 or rest == 0.5 and whole % 2 == 1 then whole = whole + 1 end

  return MathLdexp(whole, exponent - 24)
end

---@param value any
---@param what string
---@return number
local function number(value, what)
  if Type(value) ~= 'number' then
    Error(StrFormat('%s: expected a number, got %s', what, Type(value)), 3)
  end
  return value
end

local Components = { 'x', 'y', 'z', 'w' }

---@param size integer
---@param luajitName string
---@return function
local function vectorType(size, luajitName)
  local name = StrFormat('vector%d', size)
  local kind, vector, methods

  local function payloadOf(value)
    if not userdata.is(value, kind) then
      Error(StrFormat('expected a %s, got %s', name, ToString(value)), 3)
    end
    return userdata.payload(value) --[[@as table]]
  end

  local function each(left, combine, right)
    local result = {}
    for index = 1, size do
      local key = Components[index]
      result[index] = combine(left[key], right and right[key])
    end
    return vector(result[1], result[2], result[3], result[4])
  end

  local function dot(left, right)
    local sum = 0
    for index = 1, size do
      local key = Components[index]
      sum = float(sum + float(left[key] * right[key]))
    end
    return sum
  end

  methods = {
    dot = function(left, right) return dot(payloadOf(left), payloadOf(right)) end,
    ediv = function(left, right)
      return each(payloadOf(left), function(a, b) return a / b end, payloadOf(right))
    end,
    emul = function(left, right)
      return each(payloadOf(left), function(a, b) return a * b end, payloadOf(right))
    end,
    length = function(value)
      local payload = payloadOf(value)
      return float(MathSqrt(dot(payload, payload)))
    end,
    length2 = function(value)
      local payload = payloadOf(value)
      return dot(payload, payload)
    end,
  }

  kind = {
    names = { luau = StrFormat('openmw.util.Vector%d', size), luajit = luajitName },
    get = function(payload, key)
      if payload[key] then return payload[key] end
      return methods[key]
    end,
    operators = {
      __add = function(left, right)
        return each(payloadOf(left), function(a, b) return a + b end, payloadOf(right))
      end,
      __sub = function(left, right)
        return each(payloadOf(left), function(a, b) return a - b end, payloadOf(right))
      end,
      __unm = function(value)
        return each(payloadOf(value), function(a) return -a end)
      end,
      -- The product of two vectors is their dot product.
      __mul = function(left, right)
        if userdata.is(right, kind) then return dot(payloadOf(left), payloadOf(right)) end
        local factor = float(number(right, name))
        return each(payloadOf(left), function(a) return a * factor end)
      end,
      __div = function(left, right)
        local divisor = float(number(right, name))
        return each(payloadOf(left), function(a) return a / divisor end)
      end,
      __eq = function(left, right)
        local first, second = userdata.payload(left), userdata.payload(right)
        if not first or not second then return false end
        for index = 1, 4 do
          if first[Components[index]] ~= second[Components[index]] then return false end
        end
        return true
      end,
      __tostring = function(value)
        local payload, text = payloadOf(value), ''
        for index = 1, size do
          text = StrFormat('%s%s%s', text, index > 1 and ', ' or '', payload[Components[index]])
        end
        return StrFormat('(%s)', text)
      end,
    },
  }

  vector = function(...)
    local payload = {}
    for index = 1, size do
      payload[Components[index]] = float(number((select(index, ...)), name))
    end
    return userdata.create(kind, payload)
  end

  return vector
end

local vector2, vector3, vector4 =
  vectorType(2, 'osg::Vec2f'), vectorType(3, 'osg::Vec3f'), vectorType(4, 'osg::Vec4f')

local function colorPayload(value)
  return userdata.payload(value) --[[@as table]]
end

local ColorMethods = {
  asHex = function(color)
    local payload = colorPayload(color)
    return StrFormat(
      '%02x%02x%02x',
      MathFloor(float(payload.r * 255)),
      MathFloor(float(payload.g * 255)),
      MathFloor(float(payload.b * 255))
    )
  end,
  asRgb = function(color)
    local payload = colorPayload(color)
    return vector3(payload.r, payload.g, payload.b)
  end,
  asRgba = function(color)
    local payload = colorPayload(color)
    return vector4(payload.r, payload.g, payload.b, payload.a)
  end,
}

---@type OpenMWStandIn.UserdataType
local ColorType = {
  names = { luau = 'openmw.util.Color', luajit = 'Misc::Color' },
  get = function(payload, key) return payload[key] or ColorMethods[key] end,
  operators = {
    __eq = function(left, right)
      local first, second = colorPayload(left), colorPayload(right)
      return first.r == second.r
        and first.g == second.g
        and first.b == second.b
        and first.a == second.a
    end,
    __tostring = function(color)
      local payload = colorPayload(color)
      return StrFormat('(%g, %g, %g, %g)', payload.r, payload.g, payload.b, payload.a)
    end,
  },
}

local function channel(value) return MathMax(0, MathMin(1, float(number(value, 'color')))) end

local function rgba(red, green, blue, alpha)
  return userdata.create(ColorType, {
    r = channel(red),
    g = channel(green),
    b = channel(blue),
    a = channel(alpha),
  })
end

local function rgb(red, green, blue) return rgba(red, green, blue, 1) end

local function hex(value)
  if Type(value) ~= 'string' or not StrMatch(value, '^%x%x%x%x%x%x$') then
    Error(StrFormat('Invalid hex color: %s', ToString(value)), 2)
  end
  local function part(first) return ToNumber(StrSub(value, first, first + 1), 16) / 255 end
  return rgb(part(1), part(3), part(5))
end

local function commaString(value)
  local parts = {}
  for part in StrGmatch(value, '[^,]+') do
    local channelValue = StrMatch(part, '^%s*(%d+)%s*$')
    parts[#parts + 1] = channelValue
      or Error(StrFormat('Invalid comma-separated color: %s', value), 2)
  end
  if #parts ~= 3 then Error(StrFormat('Invalid comma-separated color: %s', value), 2) end
  return rgb(ToNumber(parts[1]) / 255, ToNumber(parts[2]) / 255, ToNumber(parts[3]) / 255)
end

return userdata.package('openmw.util', {
  clamp = function(value, low, high) return MathMax(low, MathMin(value, high)) end,
  color = userdata.package('openmw.util.color', {
    commaString = commaString,
    hex = hex,
    rgb = rgb,
    rgba = rgba,
  }),
  round = function(value) return MathFloor(value + 0.5) end,
  vector2 = vector2,
  vector3 = vector3,
  vector4 = vector4,
})
