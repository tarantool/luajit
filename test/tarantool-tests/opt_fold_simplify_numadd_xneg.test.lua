local tap = require('tap')

-- Tests for simplify_numadd_xneg() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_numadd_xneg'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(2)

local y1
for i = 1, 200 do
  local a, b = i + 0.5, i + 1.5
  y1 = a + (-b)
end
test:ok(y1 == -1.0, 'ADD with a NEG right operand')

local a = 2.5
local b = 1.5
local y2
for _ = 1, 200 do
  b = -b
  y2 = a + (-b)
end
test:ok(math.abs(y2 - 1.0) < 1e-10, 'ADD with NEG across a PHI')

test:done(true)
