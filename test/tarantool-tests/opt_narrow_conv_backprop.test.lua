local tap = require('tap')

-- Tests for narrow_conv_backprop() in src/lj_opt_narrow.c.
--
-- The tests cover the CSE chain, I64 SEXT and the I64 backprop
-- cache, KNUM constants in TOBIT and INDEX modes, and the ADD/SUB
-- backpropagation cache.

local test = tap.test('opt_narrow_conv_backprop'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(8)

local y

-- CSE chain in narrow_conv_backprop().
for i = 1, 200 do
  local a = bit.band(i, 255)
  local b = bit.band(i + 1, 255)
  y = bit.tobit((a + b) + 0.25) + bit.tobit((a + b) + 0.25)
end
test:ok(y == 2 * bit.tobit(200 + 201 + 0.25), 'CSE chain')

-- I64 SEXT and the I64 backprop cache.
for i = 1, 200 do
  local a = bit.band(i, 15)
  y = ffi.cast('int64_t', a + 0.5)
end
test:ok(tonumber(y) == 8, 'I64 SEXT')
for i = 1, 200 do
  local a = bit.band(i, 15)
  local b = bit.band(i + 1, 15)
  y = ffi.cast('int64_t', a * 1.0 + b)
end
test:ok(tonumber(y) == 17, 'I64 backprop cache')

local t = {}
for k = 0, 64 do t[k] = k end

-- KNUM constant backpropagation in TOBIT and INDEX modes.
for i = 1, 200 do
  local a = bit.band(i, 15)
  y = bit.tobit((a * 1.0) + 2.0)
end
test:ok(y == 10, 'KNUM constant in TOBIT mode')
for i = 1, 200 do
  local a = bit.band(i, 15)
  y = t[(a * 1.0) + 2.0]
end
test:ok(y == 10, 'KNUM constant in INDEX mode')
for i = 1, 200 do
  local a = bit.band(i, 15)
  y = bit.tobit((a + 0.5) * 2.0)
end
test:ok(y == 17, 'KNUM constant multiply in TOBIT mode')
for i = 1, 200 do
  local a = bit.band(i, 15)
  y = bit.tobit((a * 1.0) + 0.5)
end
test:ok(y == 8, 'KNUM constant add in TOBIT mode')

-- Backpropagation cache for repeated ADD/SUB conversions.
for i = 1, 200 do
  local a = bit.band(i, 10)
  y = t[a * 2 + 1] + t[a * 2 + 1]
end
test:ok(y == 34, 'ADD/SUB backprop cache')

test:done(true)
