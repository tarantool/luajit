local tap = require('tap')

-- Test for kfold_intcomp() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_intcomp'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(1)

local y = 0
for i = 1, 200 do
  if bit.band(i, 0xffffffff) >= 0 then y = y + 1 end
end
test:ok(y == 200, 'integer comparison with a constant')

test:done(true)
