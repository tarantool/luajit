local tap = require('tap')

-- Test for simplify_numsub_xneg() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_numsub_xneg'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local y
for i = 1, 200 do
  local a, b = i + 0.5, i + 1.5
  y = a - (-b)
end
test:ok(y == 402.0, 'subtraction of a NEG operand')

test:done(true)
