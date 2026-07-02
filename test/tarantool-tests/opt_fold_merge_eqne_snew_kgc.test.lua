local tap = require('tap')

-- Test for merge_eqne_snew_kgc() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_merge_eqne_snew_kgc'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local s = 'hello'
local ok = true
for i = 1, 200 do ok = string.sub(s, 1, i % 5 + 1) ~= 'hello' end
test:ok(ok == (string.sub(s, 1, 200 % 5 + 1) ~= 'hello'),
        'comparison of SNEW with a constant string')

test:done(true)
