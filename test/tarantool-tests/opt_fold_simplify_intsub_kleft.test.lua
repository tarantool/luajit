local tap = require('tap')

-- Test for simplify_intsub_kleft() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_intsub_kleft'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(1)

local y
for i = 1, 200 do
  local a = ffi.new('int64_t', i*7%97)
  y = 0 - a
end
test:ok(tonumber(y) == -42, 'subtraction from zero')

test:done(true)
