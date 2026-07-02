local tap = require('tap')

-- Tests for simplify_nummuldiv_negneg() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_nummuldiv_negneg'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(2)

local y
for i = 1, 200 do
  local a, b = i + 0.5, (i + 1) + 0.5
  y = (-a) * (-b)
end
test:ok(math.abs(y - (200.5 * 201.5)) < 1e-10, 'multiplication of NEG')
for i = 1, 200 do
  local a, b = i + 0.5, (i + 1) + 0.5
  y = (-a) / (-b)
end
test:ok(math.abs(y - (200.5 / 201.5)) < 1e-10, 'division of NEG')

test:done(true)
