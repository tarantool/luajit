local tap = require('tap')

-- Test for comm_dup() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_comm_dup'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(1)

local y
for i = 1, 200 do
  local x = bit.band(i, 255)
  y = bit.band(x, x)
end
test:ok(y == bit.band(200, 255), 'BAND of equal operands')

test:done(true)
