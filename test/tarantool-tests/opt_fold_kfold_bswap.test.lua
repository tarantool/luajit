local tap = require('tap')

-- Test for kfold_bswap() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_bswap'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(1)

local y = 0
for _ = 1, 200 do
  local a = 0x12345678
  y = bit.bswap(bit.bswap(a))
end
test:ok(y == 0x12345678, 'kfold_bswap')

test:done(true)
