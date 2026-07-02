local tap = require('tap')

-- Tests for simplify_intmul_k() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_simplify_intmul_k'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(6)

local y1
for i = 1, 200 do y1 = i * 1 end
test:ok(y1 == 200, 'multiplication by one')
for i = 1, 200 do y1 = i * 0 end
test:ok(y1 == 0, 'multiplication by zero')
for i = 1, 200 do y1 = i * 2 end
test:ok(y1 == 400, 'multiplication by two')

local y2
for i = 1, 200 do
  local n = bit.band(i, 255) + 1
  local a = ffi.new('char[?]', n)
  y2 = ffi.sizeof(a)
end
test:ok(y2 == 201, 'char VLA size')
for i = 1, 200 do
  local n = bit.band(i, 255) + 1
  local a = ffi.new('short[?]', n)
  y2 = ffi.sizeof(a)
end
test:ok(y2 == 402, 'short VLA size')
-- k == 0 is reachable only in dual-number mode.
for i = 1, 200 do
  local a = bit.band(i, 255)
  y2 = a * 0
end
test:ok(y2 == 0, 'multiplication by zero of an integer')

test:done(true)
