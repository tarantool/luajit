local tap = require('tap')

-- Tests for conv_str_tonum() in src/lj_opt_narrow.c.

local test = tap.test('opt_narrow_conv_str_tonum'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(1)

local s = '1'
local y
for i = 1, 200 do y = s + i end
test:ok(y == 201, 'string arithmetic conversion')

test:done(true)
