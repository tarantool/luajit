local tap = require('tap')

-- Test for simplify_intsub() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_intsub'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local y
for i = 1, 200 do
  local a = i
  y = a - a
end
test:ok(y == 0, 'subtraction of equal operands')

test:done(true)
