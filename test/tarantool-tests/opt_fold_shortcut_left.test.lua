local tap = require('tap')

-- Test for shortcut_left() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_shortcut_left'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local t = {[1] = -23.5}
local y
for _ = 1, 200 do
  y = math.abs(math.abs(t[1]))
end
test:ok(math.abs(y - 23.5) < 1e-10, 'ABS of ABS')

test:done(true)
