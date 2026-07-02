local tap = require('tap')

-- Test for comm_bxor() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_comm_bxor'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(1)

local y
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  y = tonumber(bit.bxor(a, a))
end
test:ok(y == 0, 'BXOR of equal int64 operands')

test:done(true)
