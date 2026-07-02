local tap = require('tap')

-- Tests for simplify_intsubsub_leftcancel() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_intsubsub_leftcancel'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(2)

local y1
for i = 1, 200 do
  local a = ffi.new('int64_t', i*7%97)
  local b = ffi.new('int64_t', i*13%89)
  y1 = (a - b) - a
end
test:ok(tonumber(y1) == -19, 'left cancellation in an int64 subtraction')

local y2
for i = 1, 200 do
  local a, b, c = i+0.5, i+1.5, i+2.5
  y2 = (a-b)-c
end
test:ok(math.abs(y2 - ((200.5-201.5)-202.5)) < 1e-9,
        'left cancellation with number operands')

test:done(true)
