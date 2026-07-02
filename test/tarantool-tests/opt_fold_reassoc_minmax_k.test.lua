local tap = require('tap')

-- Tests for reassoc_minmax_k() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_reassoc_minmax_k'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(3)

local y1
for i = 1, 200 do
  local x = bit.band(i, 255)
  y1 = math.max(math.max(x, 10), 20)
end
test:ok(y1 == math.max(math.max(bit.band(200, 255), 10), 20),
        'MAX reassociation')
for i = 1, 200 do
  local x = bit.band(i, 255)
  y1 = math.max(math.max(x, 20), 10)
end
test:ok(y1 == math.max(math.max(bit.band(200, 255), 20), 10),
        'MAX reassociation with swapped constants')

local y2
for i = 1, 200 do
  local x = bit.band(i, 15)
  local z = bit.band(i + 1, 15)
  y2 = math.min(math.min(x, z), 10)
end
test:ok(y2 == 8, 'MIN reassociation with a variable operand')

test:done(true)
