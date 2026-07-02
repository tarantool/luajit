local tap = require('tap')

-- Test for simplify_floor_conv() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_floor_conv'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(1)

local y
for i = 1, 200 do
  local a = ffi.new('uint32_t', i)
  y = math.floor(tonumber(a))
end
test:ok(y == 200, 'FLOOR of a converted cdata')

test:done(true)
