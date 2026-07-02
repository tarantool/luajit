local tap = require('tap')

-- Tests for shortcut_dropleft() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_shortcut_dropleft'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(2)

local t1 = {[1] = 23.5}
local y1
for _ = 1, 200 do
  y1 = math.abs(-tonumber(t1[1]))
end
test:ok(math.abs(y1 - 23.5) < 1e-10, 'ABS of NEG')

local t2 = {1.5}
local a = t2[1]
local y2
for _ = 1, 200 do
  a = -a
  y2 = math.abs(a)
end
test:ok(math.abs(y2 - 1.5) < 1e-10, 'ABS of NEG across a PHI')

test:done(true)
