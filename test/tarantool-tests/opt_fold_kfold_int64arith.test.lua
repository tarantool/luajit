local tap = require('tap')

-- Tests for kfold_int64arith() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_int64arith'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(3)

local y
for _ = 1, 100 do
  local a = ffi.new('int64_t', 0xaa)
  local b = ffi.new('int64_t', 0x55)
  y = tonumber(bit.band(a, b))
end
test:ok(y == 0, 'int64 BAND')
for _ = 1, 100 do
  local a = ffi.new('int64_t', 0xaa)
  local b = ffi.new('int64_t', 0x55)
  y = tonumber(bit.bor(a, b))
end
test:ok(y == 0xff, 'int64 BOR')
for _ = 1, 100 do
  local a = ffi.new('int64_t', 0xaa)
  local b = ffi.new('int64_t', 0x55)
  y = tonumber(bit.bxor(a, b))
end
test:ok(y == 0xff, 'int64 BXOR')

test:done(true)
