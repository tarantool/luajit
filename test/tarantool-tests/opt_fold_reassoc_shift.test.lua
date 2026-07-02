local tap = require('tap')

-- Tests for reassoc_shift() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_reassoc_shift'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')
local ffi = require('ffi')

test:plan(5)

local y1
for i = 1, 200 do
  local x = bit.band(i, 255)
  y1 = bit.lshift(bit.lshift(x, 16), 16)
end
test:ok(y1 == 0, 'left shift reassociation')
for i = 1, 200 do
  local x = bit.band(i, 255)
  y1 = bit.arshift(bit.arshift(x, 16), 16)
end
test:ok(y1 == bit.arshift(bit.arshift(bit.band(200, 255), 16), 16),
        'arithmetic right shift reassociation')
for i = 1, 200 do
  local x = bit.band(i, 255)
  y1 = bit.rol(bit.rol(x, 16), 16)
end
test:ok(y1 == bit.rol(bit.rol(bit.band(200, 255), 16), 16),
        'rotate reassociation')
for i = 1, 200 do
  local x = bit.band(i, 255)
  local s = i % 8
  y1 = bit.lshift(bit.lshift(x, s), 3)
end
test:ok(y1 == bit.lshift(bit.lshift(bit.band(200, 255), 200 % 8), 3),
        'left shift reassociation with a variable shift')

local y2
for i = 1, 200 do
  local a = ffi.new('int64_t', i)
  y2 = tonumber(bit.lshift(bit.lshift(a, 32), 32))
end
test:ok(y2 == 0, 'int64 left shift overflow reassociation')

test:done(true)
