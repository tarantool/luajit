local tap = require('tap')

-- Test for simplify_numsub_k() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_numsub_k'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local y
for i = 1, 200 do
  local a = i + 0.5
  y = a - 0.0
end
test:ok(math.abs(y - 200.5) < 1e-10, 'subtraction of zero')

test:done(true)
