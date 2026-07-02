local tap = require('tap')

-- Test for simplify_intadd_k() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_intadd_k'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local y
for i = 1, 200 do y = i + 0 end
test:ok(y == 200, 'addition of zero')

test:done(true)
