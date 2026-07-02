local tap = require('tap')

-- Test for simplify_conv_i64_num() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_conv_i64_num'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(1)

local y
for i = 1, 200 do
  local a = i / 1.0
  y = ffi.cast('int64_t', a)
end
test:ok(tonumber(y) == 200, 'number to int64 conversion')

test:done(true)
