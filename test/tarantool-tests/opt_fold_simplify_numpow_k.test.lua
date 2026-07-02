local tap = require('tap')

-- Tests for simplify_numpow_k() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_numpow_k'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(3)

local y
for i = 1, 200 do
  local a = i + 0.5
  y = a ^ 0
end
test:ok(y == 1.0, 'power of zero')
for i = 1, 200 do
  local a = i + 0.5
  y = a ^ 1
end
test:ok(math.abs(y - 200.5) < 1e-10, 'power of one')
for i = 1, 200 do
  local a = i + 0.5
  y = a ^ 2
end
test:ok(math.abs(y - (200.5 * 200.5)) < 1e-10, 'power of two')

test:done(true)
