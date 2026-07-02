local tap = require('tap')

-- Test for comm_dup_minmax() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_comm_dup_minmax'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(1)

local y
for i = 1, 200 do
  local x = bit.band(i, 255)
  y = math.min(x, x)
end
test:ok(y == bit.band(200, 255), 'MIN of equal operands')

test:done(true)
