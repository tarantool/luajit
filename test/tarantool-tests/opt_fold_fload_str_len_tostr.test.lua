local tap = require('tap')

-- Test for fload_str_len_tostr() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_fload_str_len_tostr'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local y
for i = 1, 200 do
  local s = tostring(i)
  y = #s
end
test:ok(y == 3, 'string length of TOSTR')

test:done(true)
