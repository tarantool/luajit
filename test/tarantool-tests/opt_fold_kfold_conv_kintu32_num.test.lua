local tap = require('tap')

-- Test for kfold_conv_kintu32_num() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_conv_kintu32_num'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(1)

local y
for _ = 1, 200 do
  local a = ffi.new('uint32_t', 0x80000000)
  y = tonumber(a)
end
test:ok(y == 2147483648.0, 'uint32 to number conversion')

test:done(true)
