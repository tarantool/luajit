local tap = require('tap')

-- Test for kfold_bnot64() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_bnot64'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(1)

local y
for _ = 1, 200 do
  local a = ffi.new('int64_t', 23)
  y = tonumber(bit.bnot(a))
end
test:ok(y == -24, 'int64 BNOT')

test:done(true)
