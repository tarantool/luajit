local tap = require('tap')

-- Test for kfold_bswap64() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_bswap64'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(1)

local y
for _ = 1, 200 do
  local a = ffi.new('int64_t', 1)
  y = tonumber(bit.bswap(a))
end
test:ok(y == 72057594037927936, 'int64 BSWAP')

test:done(true)
