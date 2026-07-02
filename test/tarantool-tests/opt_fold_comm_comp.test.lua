local tap = require('tap')

-- Test for comm_comp() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_comm_comp'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(1)

local a = ffi.new('int64_t', 23)
local y = 0
for _ = 1, 200 do
  if a <= a then y = y + 1 end
end
test:ok(y == 200, 'comparison of equal operands')

test:done(true)
