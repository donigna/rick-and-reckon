local RNG = {}
RNG.__index = RNG

-- 32-bit Mulberry32 PRNG (pure integer math with bitwise ops)
local bit = bit or bit32

local function to_uint32(x)
  return x % 4294967296
end

function RNG.new(seed)
  local self = setmetatable({}, RNG)
  self:setSeed(seed or os.time())
  return self
end

function RNG:setSeed(seed)
  if type(seed) ~= "number" then
    seed = 123456789
  end
  self.state = to_uint32(math.floor(seed))
  if self.state == 0 then
    self.state = 1
  end
  self.initialSeed = seed
end

function RNG:next32()
  -- Mulberry32
  local s = to_uint32(self.state + 0x6D2B79F5)
  self.state = s
  local t
  if bit then
    t = bit.bxor(s, bit.rshift(s, 15))
    t = to_uint32(t * to_uint32(bit.bor(s, 1)))
    t = bit.bxor(t, to_uint32(t + bit.bxor(t, bit.rshift(t, 7)) * to_uint32(bit.bor(t, 61))))
    return to_uint32(bit.bxor(t, bit.rshift(t, 14)))
  else
    -- Fallback without bit library
    local a = (s % 65536)
    local b = math.floor(s / 65536)
    return to_uint32((a * 36969 + b) % 4294967296)
  end
end

-- Returns float in [0, 1)
function RNG:random(a, b)
  local r = self:next32() / 4294967296.0
  if not a and not b then
    return r
  elseif a and not b then
    return 1 + math.floor(r * a)
  else
    return a + math.floor(r * (b - a + 1))
  end
end

function RNG:choice(list)
  if not list or #list == 0 then return nil end
  local idx = self:random(1, #list)
  return list[idx]
end

function RNG:shuffle(list)
  for i = #list, 2, -1 do
    local j = self:random(1, i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end

return RNG
