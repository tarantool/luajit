local tap = require('tap')

-- Tests for shortcut_leftleft() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_shortcut_leftleft'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(3)

local y1
for i = 1, 200 do
  local a = i + 0.5
  y1 = -(-a)
end
test:ok(math.abs(y1 - 200.5) < 1e-10, 'NEG of NEG')

local y2
for i = 1, 200 do
  y2 = bit.bnot(bit.bnot(i))
end
test:ok(y2 == 200, 'BNOT of BNOT')

local x = 0
local y3
for _ = 1, 200 do
  x = bit.bnot(x)
  y3 = bit.bnot(x)
end
test:ok(y3 == -1, 'BNOT of BNOT across a PHI')

test:done(true)
