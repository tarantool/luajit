local tap = require('tap')

-- Test for simplify_shiftk_andk() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_shiftk_andk'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(1)

local y
for i = 1, 200 do
  local a = bit.band(i, 255)
  local b = bit.band(i + 1, 15)
  y = bit.lshift(bit.band(a, b), 3)
end
test:ok(y == bit.lshift(bit.band(bit.band(200, 255),
                                 bit.band(201, 15)), 3),
        'shift of BAND')

test:done(true)
