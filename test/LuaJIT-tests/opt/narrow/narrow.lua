-- Tests for the narrowing conversions in src/lj_opt_narrow.c.
--
-- bit.band() results are integers, so (a + b) is recorded as ADDOV
-- (and (a - b) as SUBOV).  Adding 0.25 forces CONV(INT->NUM) and
-- TOBIT(num), which makes narrow_convert backpropagate through the
-- overflow-checked operation and reach narrow_stripov_backprop().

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
