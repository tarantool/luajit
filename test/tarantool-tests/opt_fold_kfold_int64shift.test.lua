local tap = require('tap')

-- Test for kfold_int64shift() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_int64shift'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(1)

local y
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  y = tonumber(bit.rol(a, 1))
end
test:ok(y == tonumber(bit.rol(ffi.new('int64_t', 200), 1)),
        'int64 rotate')

test:done(true)
