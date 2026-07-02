local tap = require('tap')

-- Tests for kfold_int64arith2() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_int64arith2'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(8)

local y
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  local z = ffi.new('int64_t', 0)
  y = tonumber(a - z)
end
test:ok(y == 200, 'int64 subtraction of a zero cdata')
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  local k = ffi.new('int64_t', 5)
  y = tonumber(a - k)
end
test:ok(y == 195, 'int64 subtraction of a cdata')
for _ = 1, 200 do
  local a = ffi.new('int64_t', 23)
  local b = ffi.new('int64_t', 11)
  y = tonumber(a / b)
end
test:ok(y == 2, 'signed int64 division')
for _ = 1, 200 do
  local a = ffi.new('int64_t', 23)
  local b = ffi.new('int64_t', 11)
  y = tonumber(a % b)
end
test:ok(y == 1, 'signed int64 modulo')
for _ = 1, 200 do
  local a = ffi.new('uint64_t', 23)
  local b = ffi.new('uint64_t', 11)
  y = tonumber(a / b)
end
test:ok(y == 2, 'unsigned int64 division')
for _ = 1, 200 do
  local a = ffi.new('uint64_t', 23)
  local b = ffi.new('uint64_t', 11)
  y = tonumber(a % b)
end
test:ok(y == 1, 'unsigned int64 modulo')
for _ = 1, 200 do
  local a = ffi.new('int64_t', 2)
  local b = ffi.new('int64_t', 3)
  y = tonumber(a ^ b)
end
test:ok(y == 8, 'signed int64 power')
for _ = 1, 200 do
  local a = ffi.new('uint64_t', 2)
  local b = ffi.new('uint64_t', 3)
  y = tonumber(a ^ b)
end
test:ok(y == 8, 'unsigned int64 power')

test:done(true)
