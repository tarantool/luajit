local tap = require('tap')

-- Test for kfold_bnot() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_bnot'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(1)

local y = 0
for _ = 1, 100 do
  local a = 23
  y = bit.bnot(bit.bnot(a))
end
test:ok(y == 23, 'kfold_bnot')

test:done(true)
