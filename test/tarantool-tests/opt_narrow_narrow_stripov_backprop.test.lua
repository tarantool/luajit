local tap = require('tap')

-- Tests for the narrow_stripov_backprop() conversions in
-- src/lj_opt_narrow.c.
--
-- bit.band() results are integers, so (a + b) is recorded as
-- ADDOV (and (a - b) as SUBOV). Adding 0.25 forces CONV(INT->NUM)
-- and TOBIT(num), which makes narrow_convert backpropagate
-- through the overflow-checked operation and reach
-- narrow_stripov_backprop().

local test = tap.test('opt_narrow_narrow_stripov_backprop'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(3)

-- bit.band results are integers, so a+b is recorded as ADDOV
-- even in single-number mode. (a+b)+0.25 forces CONV(INT->NUM)
-- and TOBIT(num), so narrow_convert backpropagates through
-- ADDOV and calls narrow_stripov_backprop.
local y1 = 0
for i = 1, 200 do
  local a = bit.band(i + 1000000, 0x7fffffff)
  local b = bit.band(i, 255)
  y1 = y1 + bit.tobit((a + b) + 0.25)
end
local z1 = 0
for i = 1, 200 do
  local a = bit.band(i + 1000000, 0x7fffffff)
  local b = bit.band(i, 255)
  z1 = z1 + bit.tobit(a + b)
end
test:ok(y1 == z1, 'narrow_stripov_backprop with ADDOV')

-- Same as above, but with SUBOV.
local y2 = 0
for i = 1, 200 do
  local a = bit.band(i + 2000000, 0x7fffffff)
  local b = bit.band(i, 255)
  y2 = y2 + bit.tobit((a - b) + 0.25)
end
local z2 = 0
for i = 1, 200 do
  local a = bit.band(i + 2000000, 0x7fffffff)
  local b = bit.band(i, 255)
  z2 = z2 + bit.tobit(a - b)
end
test:ok(y2 == z2, 'narrow_stripov_backprop with SUBOV')

-- MULOV + IRCONV_ANY (dual-number mode).
local y3
for i = 1, 200 do
  local a = bit.band(i, 255)
  local b = bit.band(i + 1, 255)
  y3 = bit.tobit((a * b) + 0.25)
end
test:ok(y3 == bit.tobit(200 * 201 + 0.25),
        'narrow_stripov_backprop with MULOV')

test:done(true)
