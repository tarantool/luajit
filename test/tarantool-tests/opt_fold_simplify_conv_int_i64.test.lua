local tap = require('tap')

-- Tests for simplify_conv_int_i64() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_conv_int_i64'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(4)

local y1_
for i = 1, 200 do
  local a = i
  y1_ = tonumber(ffi.cast('int32_t', ffi.cast('int64_t', a)))
end
test:ok(y1_ == 200, 'CONV(CONV) of an integer')

local y1, y2 = 0, 0
-- A CNEWI-boxed int64 is immediately truncated back to
-- int32/uint32. fload_cdata_int64_cnew folds the FLOAD back to
-- the inner CONV, so simplify_conv_int_i64 sees CONV(CONV).
for i = 1, 1000 do
  local a = ffi.cast('int64_t', bit.band(i, 255))
  local b = ffi.cast('int32_t', a)
  y1 = y1 + tonumber(b)
end
for i = 1, 1000 do
  local a = ffi.cast('int64_t', bit.band(i, 255))
  local b = ffi.cast('uint32_t', a)
  y2 = y2 + tonumber(b)
end
local ref = 0
for i = 1, 1000 do ref = ref + bit.band(i, 255) end
test:ok(y1 == ref and y2 == ref, 'CNEWI int64 truncated to int32/uint32')

local y3
for i = 1, 1000 do
  local a = ffi.cast('int64_t', i + 0.5)
  local b = ffi.cast('int32_t', a)
  y3 = (y3 or 0) + tonumber(b)
end
test:ok(y3 == 500500, 'CNEWI int64 from a number truncated to int32')

local y4
for _ = 1, 200 do
  local a = ffi.new('int64_t', 0x123456789ABC)
  y4 = tonumber(ffi.cast('int32_t', a))
end
test:ok(y4 == tonumber(ffi.cast('int32_t',
                               ffi.new('int64_t', 0x123456789ABC))),
        'CONV(CONV) of a constant int64')

test:done(true)
