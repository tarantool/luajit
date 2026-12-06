-- Tests for the narrowing conversions in src/lj_opt_narrow.c.
--
-- bit.band() results are integers, so (a + b) is recorded as ADDOV
-- (and (a - b) as SUBOV).  Adding 0.25 forces CONV(INT->NUM) and
-- TOBIT(num), which makes narrow_convert backpropagate through the
-- overflow-checked operation and reach narrow_stripov_backprop().
--
-- The other tests cover string-to-number conversions (conv_str_tonum),
-- string/number/bad-type arguments of the string and bit libraries
-- (lj_opt_narrow_toint/tobit), and the backpropagation cache and
-- constant paths of narrow_conv_backprop().

do --- narrow_stripov_backprop
  -- bit.band results are integers, so a+b is recorded as ADDOV
  -- even in single-number mode. (a+b)+0.25 forces CONV(INT->NUM)
  -- and TOBIT(num), so narrow_convert backpropagates through
  -- ADDOV and calls narrow_stripov_backprop.
  local bit = require("bit")
  local y = 0
  for i=1,200 do
    local a = bit.band(i + 1000000, 0x7fffffff)
    local b = bit.band(i, 255)
    y = y + bit.tobit((a + b) + 0.25)
  end
  local z = 0
  for i=1,200 do
    local a = bit.band(i + 1000000, 0x7fffffff)
    local b = bit.band(i, 255)
    z = z + bit.tobit(a + b)
  end
  assert(y == z)
  -- Same as above, but with SUBOV.
  local bit = require("bit")
  local y = 0
  for i=1,200 do
    local a = bit.band(i + 2000000, 0x7fffffff)
    local b = bit.band(i, 255)
    y = y + bit.tobit((a - b) + 0.25)
  end
  local z = 0
  for i=1,200 do
    local a = bit.band(i + 2000000, 0x7fffffff)
    local b = bit.band(i, 255)
    z = z + bit.tobit(a - b)
  end
  assert(y == z)
end

do --- string arithmetic
  local s = "1"
  local y
  for i=1,200 do y = s + i end
  assert(y == 201)
end

do --- integer argument conversion
  local y
  for i=1,200 do y = string.rep("x", "3") end
  assert(y == "xxx")
  for i=1,200 do y = string.rep("x", 3) end
  assert(y == "xxx")
  for i=1,200 do y = string.rep("x", i % 5 + 1) end
  assert(#y == 1)
  for i=1,200 do
    assert(not pcall(function() return string.rep("x", {}) end))
  end
end

do --- bitop arguments
  local bit = require("bit")
  local y
  for i=1,200 do y = bit.band("3", 1) end
  assert(y == 1)
  for i=1,200 do y = bit.tobit("3") end
  assert(y == 3)
  for i=1,200 do
    assert(not pcall(function() return bit.band({}, 1) end))
  end
end

do --- narrow backprop +ffi
  local bit = require("bit")
  local ffi = require("ffi")
  local y

  -- MULOV + IRCONV_ANY (dual-number mode).
  for i=1,200 do
    local a = bit.band(i, 255)
    local b = bit.band(i + 1, 255)
    y = bit.tobit((a * b) + 0.25)
  end
  assert(y == bit.tobit(200 * 201 + 0.25))

  -- CSE chain in narrow_conv_backprop().
  for i=1,200 do
    local a = bit.band(i, 255)
    local b = bit.band(i + 1, 255)
    y = bit.tobit((a + b) + 0.25) + bit.tobit((a + b) + 0.25)
  end
  assert(y == 2 * bit.tobit(200 + 201 + 0.25))

  -- I64 SEXT and the I64 backprop cache.
  for i=1,200 do
    local a = bit.band(i, 15)
    y = ffi.cast("int64_t", a + 0.5)
  end
  assert(tonumber(y) == 8)
  for i=1,200 do
    local a = bit.band(i, 15)
    local b = bit.band(i + 1, 15)
    y = ffi.cast("int64_t", a * 1.0 + b)
  end
  assert(tonumber(y) == 17)

  -- INDEX mode and the ADD/SUB backpropagation.
  local t = {}
  for k=0,64 do t[k] = k end
  for i=1,200 do
    local a = bit.band(i, 15)
    y = t[a * 2]
  end
  assert(y == 16)

  -- KNUM constant backpropagation in TOBIT and INDEX modes.
  for i=1,200 do
    local a = bit.band(i, 15)
    y = bit.tobit((a * 1.0) + 2.0)
  end
  assert(y == 10)
  for i=1,200 do
    local a = bit.band(i, 15)
    y = t[(a * 1.0) + 2.0]
  end
  assert(y == 10)
  for i=1,200 do
    local a = bit.band(i, 15)
    y = bit.tobit((a + 0.5) * 2.0)
  end
  assert(y == 17)
  for i=1,200 do
    local a = bit.band(i, 15)
    y = bit.tobit((a * 1.0) + 0.5)
  end
  assert(y == 8)

  -- Backpropagation cache for repeated ADD/SUB conversions.
  for i=1,200 do
    local a = bit.band(i, 10)
    y = t[a * 2 + 1] + t[a * 2 + 1]
  end
  assert(y == 34)
end
