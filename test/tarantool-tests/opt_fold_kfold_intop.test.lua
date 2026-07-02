local tap = require('tap')

-- Test for kfold_intop() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_intop'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(1)

local b = ffi.new('uint8_t[8]')
-- A constant fill value folds MUL KINT KINT in crec_fill().
for _ = 1, 200 do ffi.fill(b, 4, 0x12) end
test:ok(b[0] == 0x12 and b[3] == 0x12, 'constant MUL in ffi.fill()')

test:done(true)
