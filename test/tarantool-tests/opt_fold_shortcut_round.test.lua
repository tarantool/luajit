local tap = require('tap')

-- Tests for shortcut_round() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_shortcut_round'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(3)

local y
for i = 1, 200 do y = math.floor(math.floor(i + 0.5)) end
test:ok(y == 200, 'FLOOR of FLOOR')
for i = 1, 200 do y = math.ceil(math.ceil(i - 0.5)) end
test:ok(y == 200, 'CEIL of CEIL')
for i = 1, 200 do
  local a = i + 0.5
  y = math.floor(math.sqrt(a))
end
test:ok(y == math.floor(math.sqrt(200.5)), 'FLOOR of SQRT')

test:done(true)
