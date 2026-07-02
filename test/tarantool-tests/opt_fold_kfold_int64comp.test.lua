local tap = require('tap')

-- Tests for kfold_int64comp() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_int64comp'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(6)

local y1 = 0
for _ = 1, 200 do
  local a = ffi.new('int64_t', 23)
  local b = ffi.new('int64_t', 11)
  if a >= b then y1 = y1 + 1 end
end
test:ok(y1 == 200, 'signed int64 comparison')

local y2 = 0
for _ = 1, 200 do
  local a = ffi.new('uint64_t', 23)
  local b = ffi.new('uint64_t', 11)
  if a >= b then y2 = y2 + 1 end
end
test:ok(y2 == 200, 'unsigned int64 comparison')

local y3 = 0
for _ = 1, 200 do
  local a = ffi.new('uint32_t', 1)
  local b = ffi.new('uint32_t', 2)
  if a < b then y3 = y3 + 1 end
end
test:ok(y3 == 200, 'uint32 comparison')

local y4 = 0
for _ = 1, 100 do
  local a = ffi.new('int64_t', 23)
  local b = ffi.new('int64_t', 11)
  if a > b then y4 = y4 + 1 end
end
test:ok(y4 == 100, 'signed int64 greater-than comparison')

local y5 = 0
for _ = 1, 100 do
  local a = ffi.new('int64_t', 23)
  local b = ffi.new('int64_t', 23)
  if a == b then y5 = y5 + 1 end
end
test:ok(y5 == 100, 'signed int64 equality comparison')

local y6 = 0
for _ = 1, 100 do
  local a = ffi.new('uint64_t', 23)
  local b = ffi.new('uint64_t', 11)
  if a > b then y6 = y6 + 1 end
end
test:ok(y6 == 100, 'unsigned int64 greater-than comparison')

test:done(true)
