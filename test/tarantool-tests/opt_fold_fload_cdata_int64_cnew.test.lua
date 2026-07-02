local tap = require('tap')

-- Tests for fload_cdata_int64_cnew() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_fload_cdata_int64_cnew'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(2)

local y1 = 0
-- A CNEWI-boxed int64 is immediately truncated back to
-- int32/uint32.
for i = 1, 1000 do
  local a = ffi.cast('int64_t', bit.band(i, 255))
  local b = ffi.cast('int32_t', a)
  y1 = y1 + tonumber(b)
end
local ref1 = 0
for i = 1, 1000 do ref1 = ref1 + bit.band(i, 255) end
test:ok(y1 == ref1, 'CNEWI int64 truncated to int32')

local y2 = 0
for i = 1, 1000 do
  local a = ffi.cast('int64_t', bit.band(i, 255))
  local b = ffi.cast('uint32_t', a)
  y2 = y2 + tonumber(b)
end
local ref2 = 0
for i = 1, 1000 do ref2 = ref2 + bit.band(i, 255) end
test:ok(y2 == ref2, 'CNEWI int64 truncated to uint32')

test:done(true)
