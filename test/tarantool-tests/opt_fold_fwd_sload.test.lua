local tap = require('tap')

-- Test for fwd_sload() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_fwd_sload'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local function f(...)
  local y
  for _ = 1, 200 do y = select('#', ...) end
  return y
end
test:ok(f(1, 2, 3) == 3, 'vararg frame load')

test:done(true)
