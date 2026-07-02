local tap = require('tap')

-- Tests for simplify_andor_k64() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_andor_k64'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(3)

local y1
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  local b = ffi.new('int64_t', i + 1)
  y1 = tonumber(bit.band(bit.bor(a, b), 0xffLL))
end
test:ok(y1 == 201, 'BAND of BOR with a variable operand')

local y2
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  y2 = tonumber(bit.bor(bit.band(a, 0xffff0000LL), 0x0000ffffLL))
end
test:ok(y2 == 65535, 'BOR of BAND with int64 constants')

local y3
for i = 1, 200 do
  local a = ffi.new('uint64_t', i)
  -- 2^63 is exactly representable and fits in uint64_t, so
  -- this is portable (0xffffffffffffffff as a double is 2^64
  -- and overflows).
  y3 = tonumber(bit.band(bit.bor(a, 1), 0x8000000000000000))
end
test:ok(y3 == 0, 'BAND of BOR with a 64-bit sign constant')

test:done(true)
