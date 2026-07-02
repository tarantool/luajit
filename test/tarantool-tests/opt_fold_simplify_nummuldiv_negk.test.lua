local tap = require('tap')

-- Test for simplify_nummuldiv_negk() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_nummuldiv_negk'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local y
for i = 1, 200 do
  local a = i + 0.5
  y = (-a) * 2.0
end
test:ok(math.abs(y - (-200.5 * 2.0)) < 1e-10,
        'multiplication of NEG by a constant')

test:done(true)
