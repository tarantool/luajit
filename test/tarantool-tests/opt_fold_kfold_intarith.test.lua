local tap = require('tap')

-- Tests for kfold_intarith() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_intarith'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(4)

local y1 = 0
for _ = 1, 100 do
  local a = 23
  y1 = bit.bxor(a, a)
end
test:ok(y1 == 0, 'BXOR of equal constants')

local y2 = 0
for _ = 1, 100 do
  local a = 2
  y2 = bit.arshift(-1, a)
end
test:ok(y2 == -1, 'BSAR of constant operands')
for _ = 1, 100 do
  local a = 2
  y2 = bit.rol(-1, a)
end
test:ok(y2 == -1, 'BROL of constant operands')
for _ = 1, 100 do
  local a = 2
  y2 = bit.ror(-1, a)
end
test:ok(y2 == -1, 'BROR of constant operands')

test:done(true)
