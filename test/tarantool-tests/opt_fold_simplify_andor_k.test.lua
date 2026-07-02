local tap = require('tap')

-- Tests for simplify_andor_k() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_andor_k'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(2)

local y1 = 0
for i = 1, 100 do
  local a = i
  y1 = bit.band(bit.bor(a, 0xf0), 0x0f)
end
test:ok(y1 == 4, 'BAND of BOR with constants')

local y2 = 0
for i = 1, 100 do
  local a = i
  y2 = bit.bor(bit.band(a, -256), 0xff)
end
test:ok(y2 == 255, 'BOR of BAND with constants')

test:done(true)
