local tap = require('tap')

-- Tests for kfold_int64comp0() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_int64comp0'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(3)

local y1 = 0
for _ = 1, 200 do
  local a = ffi.new('int64_t', -5)
  local z = ffi.new('int64_t', 0)
  if a >= z then y1 = y1 + 1 end
end
test:ok(y1 == 0, 'signed int64 comparison with zero')

local y2 = 0
for _ = 1, 200 do
  local a = ffi.new('uint64_t', 5)
  local z = ffi.new('uint64_t', 0)
  if a >= z then y2 = y2 + 1 end
end
test:ok(y2 == 200, 'unsigned int64 comparison with zero')

local t = ffi.new('uint64_t[1]', 23)
local y3 = 0
for _ = 1, 200 do
  if t[0] >= 0 then y3 = y3 + 1 end
end
test:ok(y3 == 200, 'uint64_t array field compared with zero')

test:done(true)
