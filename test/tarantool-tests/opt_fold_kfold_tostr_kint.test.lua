local tap = require('tap')

-- Test for kfold_tostr_kint() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_tostr_kint'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local y
for i = 1, 200 do
  local c = string.char(65 + i % 26)
  y = #c
end
test:ok(y == 1, 'TOSTR of a constant integer')

test:done(true)
