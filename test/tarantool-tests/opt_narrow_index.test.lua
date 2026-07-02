local tap = require('tap')

-- Tests for lj_opt_narrow_index() in src/lj_opt_narrow.c.

local test = tap.test('opt_narrow_index'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(1)

-- INDEX mode and the ADD/SUB backpropagation.
local t = {}
for k = 0, 64 do t[k] = k end
local y
for i = 1, 200 do
  local a = bit.band(i, 15)
  y = t[a * 2]
end
test:ok(y == 16, 'table indexing with a numeric key')

test:done(true)
