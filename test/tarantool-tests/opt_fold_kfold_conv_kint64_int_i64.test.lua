local tap = require('tap')

-- Test for kfold_conv_kint64_int_i64() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_conv_kint64_int_i64'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(1)

local y
for _ = 1, 200 do
  local a = ffi.new('int64_t', 0x123456789ABC)
  y = tonumber(ffi.cast('int32_t', a))
end
test:ok(y == tonumber(ffi.cast('int32_t',
                               ffi.new('int64_t', 0x123456789ABC))),
        'int64 constant truncated to int32')

test:done(true)
