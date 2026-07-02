local tap = require('tap')

-- Tests for simplify_numadd_negx() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_numadd_negx'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(2)

local y1
for i = 1, 200 do
  local a, b = i + 0.5, 2.5
  y1 = (-a) + b
end
test:ok(math.abs(y1 - (-200.5 + 2.5)) < 1e-10, 'ADD of NEG')

local b = 1.5
local y2
for _ = 1, 200 do
  b = -b
  y2 = (-b) + 2.5
end
test:ok(math.abs(y2 - 1.0) < 1e-10, 'ADD of NEG across a PHI')

test:done(true)
