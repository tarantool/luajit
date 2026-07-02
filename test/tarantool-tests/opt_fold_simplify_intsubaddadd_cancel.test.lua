local tap = require('tap')

-- Tests for simplify_intsubaddadd_cancel() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_intsubaddadd_cancel'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(4)

local y
-- (i + j1) - (i + j2)
for i = 1, 200 do
  local j1 = ffi.new('int64_t', i*7%97)
  local j2 = ffi.new('int64_t', i*13%89)
  local k = ffi.new('int64_t', i*17%83)
  y = (k + j1) - (k + j2)
end
test:ok(tonumber(y) == 23, 'cancellation of the left operand')
-- (i + j1) - (j2 + i)
for i = 1, 200 do
  local j1 = ffi.new('int64_t', i*7%97)
  local k = ffi.new('int64_t', i*17%83)
  local j2 = ffi.new('int64_t', i*13%89)
  y = (k + j1) - (j2 + k)
end
test:ok(tonumber(y) == 23, 'cancellation of the right operand')
-- (j1 + i) - (i + j2)
for i = 1, 200 do
  local j2 = ffi.new('int64_t', i*13%89)
  local k = ffi.new('int64_t', i*17%83)
  local j1 = ffi.new('int64_t', i*7%97)
  y = (j1 + k) - (k + j2)
end
test:ok(tonumber(y) == 23, 'cancellation of the second operand')
-- (j1 + i) - (j2 + i)
for i = 1, 200 do
  local k = ffi.new('int64_t', i*17%83)
  local j1 = ffi.new('int64_t', i*7%97)
  local j2 = ffi.new('int64_t', i*13%89)
  y = (j1 + k) - (j2 + k)
end
test:ok(tonumber(y) == 23, 'cancellation of the fourth operand')

test:done(true)
