local tap = require('tap')

-- Tests for reassoc_bxor() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_reassoc_bxor'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(5)

local y1
for i = 1, 200 do
  local x = bit.band(i, 255)
  local z = bit.band(i + 1, 255)
  y1 = bit.bxor(bit.bxor(x, z), z)
end
test:ok(y1 == bit.band(200, 255), 'BXOR reassociation')

local y2
for i = 1, 200 do
  local a = bit.band(i, 15)
  local b = bit.band(i + 1, 15)
  y2 = bit.bxor(bit.bxor(a, b), b)
end
test:ok(y2 == 8, 'BXOR reassociation with the right operand')

local y3
for i = 1, 200 do
  local a = bit.band(i, 15)
  local b = bit.band(i + 1, 15)
  y3 = bit.bxor(bit.bxor(a, b), a)
end
test:ok(y3 == 9, 'BXOR reassociation with the left operand')

local y4
local a = 0
for _ = 1, 200 do
  local b = bit.bxor(a, 1)
  a = b
  y4 = bit.bxor(b, 2)
end
test:ok(y4 == 2, 'BXOR reassociation across a PHI')

local y5
for i = 1, 200 do
  local a5 = bit.band(i, 15)
  local b = bit.band(i + 1, 15)
  local c = bit.band(i + 2, 15)
  y5 = bit.bxor(bit.bxor(a5, b), c)
end
test:ok(y5 == bit.bxor(bit.bxor(8, 9), 10),
        'BXOR reassociation without cancellation')

test:done(true)
