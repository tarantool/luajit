local tap = require('tap')

-- Tests for lj_opt_narrow_cindex() in src/lj_opt_narrow.c.

local test = tap.test('opt_narrow_cindex'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(1)

local arr = ffi.new('int32_t[64]')
for k = 0, 63 do arr[k] = k end
local y
for i = 1, 200 do
  local k = bit.band(i, 15)
  y = arr[k * 2 + 1]
end
test:ok(y == 17, 'FFI array indexing')

test:done(true)
