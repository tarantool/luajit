local tap = require('tap')

-- Tests for reassoc_dup() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_reassoc_dup'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(2)

local y1
for i = 1, 200 do
  local x = bit.band(i, 255)
  local z = bit.band(i + 1, 255)
  y1 = bit.band(bit.band(x, z), x)
end
test:ok(y1 == bit.band(bit.band(bit.band(200, 255), bit.band(201, 255)),
                      bit.band(200, 255)), 'BAND reassociation')

local y2
for i = 1, 200 do
  local a = bit.band(i, 15)
  local b = bit.band(i + 1, 15)
  y2 = bit.band(bit.band(a, b), b)
end
test:ok(y2 == 8, 'BAND reassociation with the right operand')

test:done(true)
