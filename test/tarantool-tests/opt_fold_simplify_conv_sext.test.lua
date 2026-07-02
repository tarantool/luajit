local tap = require('tap')

-- Tests for simplify_conv_sext() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_conv_sext'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(6)

local y1
for i = 1, 200 do
  local a = ffi.new('int32_t', i)
  local b = ffi.new('int32_t', i+1)
  y1 = (a - b) - a
end
test:ok(tonumber(y1) == -201, 'int32 sign extension in a subtraction')

local y2
for _ = 1, 200 do
  local a = ffi.new('int16_t', -2)
  y2 = tonumber(a)
end
test:ok(y2 == -2, 'int16 to number conversion')

local y3
for _ = 1, 200 do
  local a = ffi.new('uint16_t', 0xFFFF)
  y3 = tonumber(a)
end
test:ok(y3 == 0xFFFF, 'uint16 to number conversion')

local t8 = ffi.new('uint8_t[1]', 200)
local y4
for _ = 1, 200 do y4 = ffi.cast('int64_t', t8[0]) end
test:ok(tonumber(y4) == 200, 'uint8_t field sign extension')

local t16 = ffi.new('uint16_t[1]', 200)
local y5
for _ = 1, 200 do y5 = ffi.cast('int64_t', t16[0]) end
test:ok(tonumber(y5) == 200, 'uint16_t field sign extension')

local y6
for i = 1, 200 do y6 = ffi.cast('int64_t', i) end
test:ok(tonumber(y6) == 200, 'SCEV induction variable sign extension')

test:done(true)
