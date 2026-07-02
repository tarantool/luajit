local tap = require('tap')

-- Test for simplify_intmod_kleft() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_intmod_kleft'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local y
for i = 1, 200 do y = 0 % i end
test:ok(y == 0, 'modulo of zero by a variable')

test:done(true)
