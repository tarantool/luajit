local tap = require('tap')

-- Tests for simplify_nummuldiv_k() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_nummuldiv_k'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(4)

local y1
for i = 1, 200 do
  local a = i + 0.5
  y1 = a * 1.0
end
test:ok(math.abs(y1 - 200.5) < 1e-10, 'multiplication by one')
for i = 1, 200 do
  local a = i + 0.5
  y1 = a / 1.0
end
test:ok(math.abs(y1 - 200.5) < 1e-10, 'division by one')
for i = 1, 200 do
  local a = i + 0.5
  y1 = a * (-1.0)
end
test:ok(y1 == -200.5, 'multiplication by minus one')

local y2
for i = 1, 200 do y2 = (i + 0.5) / 0x1p1023 end
test:ok(y2 == 200.5 / 0x1p1023, 'division with an extreme exponent')

test:done(true)
