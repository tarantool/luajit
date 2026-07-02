local tap = require('tap')

-- Tests for bufput_kfold_fmt() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_bufput_kfold_fmt'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(2)

local y
for _ = 1, 200 do y = #string.format('%10s', 'abc') end
test:ok(y == 10, 'string.format() with %10s')
for _ = 1, 200 do y = #string.format('%5c', 65) end
test:ok(y == 5, 'string.format() with %5c')

test:done(true)
