local tap = require('tap')

-- Test for simplify_shift2_ki() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_shift2_ki'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(1)

local y = 0
for i = 1, 200 do
  local s = i % 32
  y = bit.arshift(-1, s)
end
test:ok(y == -1, 'arithmetic right shift of minus one')

test:done(true)
