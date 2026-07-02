local tap = require('tap')

-- Tests for simplify_shift_ik() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_shift_ik'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(3)

local y
for i = 1, 200 do
  local a = i
  y = bit.lshift(a, 33)
end
test:ok(y == bit.lshift(200, 33), 'left shift by 33')
for i = 1, 200 do
  local a = i
  y = bit.rshift(a, 35)
end
test:ok(y == bit.rshift(200, 35), 'right shift by 35')
for i = 1, 200 do
  local a = bit.bxor(i, -1)
  y = bit.arshift(a, 35)
end
test:ok(y == bit.arshift(bit.bxor(200, -1), 35),
        'arithmetic right shift by 35')

test:done(true)
