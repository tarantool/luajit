local tap = require('tap')

-- Test for simplify_intmul_k32() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_intmul_k32'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(1)

local b = ffi.new('uint8_t[8]')
-- A variable fill value reaches simplify_intmul_k32().
for i = 1, 200 do ffi.fill(b, 4, i) end
test:ok(b[0] == 200 and b[3] == 200, 'variable MUL in ffi.fill()')

test:done(true)
