local tap = require('tap')

-- Tests for simplify_intmul_k64() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_intmul_k64'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(4)

local y
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  y = tonumber(a * 0LL)
end
test:ok(y == 0, 'multiplication by 0LL')
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  y = tonumber(a * 1LL)
end
test:ok(y == 200, 'multiplication by 1LL')
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  y = tonumber(a * 2LL)
end
test:ok(y == 400, 'multiplication by 2LL')
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  y = tonumber(a * 3LL)
end
test:ok(y == 600, 'multiplication by 3LL')

test:done(true)
