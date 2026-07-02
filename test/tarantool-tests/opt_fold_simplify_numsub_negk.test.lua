local tap = require('tap')

-- Test for simplify_numsub_negk() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_numsub_negk'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local y
for i = 1, 200 do
  local a = i + 0.5
  y = (-a) - 5.0
end
test:ok(math.abs(y - (-200.5 - 5.0)) < 1e-10,
        'subtraction of a constant from NEG')

test:done(true)
