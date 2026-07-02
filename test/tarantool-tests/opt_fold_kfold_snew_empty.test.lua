local tap = require('tap')

-- Test for kfold_snew_empty() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_snew_empty'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local s = 'hello'
local y
for _ = 1, 200 do y = string.sub(s, 3, 2) end
test:ok(y == '', 'empty string range')

test:done(true)
