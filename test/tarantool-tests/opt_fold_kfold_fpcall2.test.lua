local tap = require('tap')

-- Tests for kfold_fpcall2() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_fpcall2'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(2)

local y1
for i = 1, 200 do
  local a, b = i + 0.5, i + 1.5
  y1 = math.atan2(a, b)
end
test:ok(math.abs(y1 - math.atan2(200.5, 201.5)) < 1e-9,
        'ATAN2 with variable operands')

local y2
for i = 1, 200 do
  local a = i + 0.5
  y2 = math.atan2(1.5, a)
end
test:ok(math.abs(y2 - math.atan2(1.5, 200.5)) < 1e-9,
        'ATAN2 with a constant first operand')

test:done(true)
