local tap = require('tap')

-- Test for kfold_numcomp() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_numcomp'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local x, k, t = 0, 1.5, {1, [1.5] = 2}
for _ = 1, 200 do
  x = x + t[k]
  k = k == 1 and 1.5 or 1
end
test:ok(x == 300, 'number comparison')

test:done(true)
