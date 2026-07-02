local tap = require('tap')

-- Tests for simplify_bor_k() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_bor_k'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(2)

local y1
for i = 1, 200 do
  local a = bit.band(i, 255)
  y1 = bit.bor(a, 0)
end
test:ok(y1 == bit.band(200, 255), 'BOR with zero')

local y2
for i = 1, 200 do
  local a = bit.band(i, 255)
  y2 = bit.bor(a, -1)
end
test:ok(y2 == -1, 'BOR with minus one')

test:done(true)
