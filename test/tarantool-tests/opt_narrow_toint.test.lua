local tap = require('tap')

-- Tests for lj_opt_narrow_toint() in src/lj_opt_narrow.c.

local test = tap.test('opt_narrow_toint'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local bit = require('bit')

test:plan(7)

local y1
for _ = 1, 200 do y1 = string.rep('x', '3') end
test:ok(y1 == 'xxx', 'string.rep() with a string length')
for _ = 1, 200 do y1 = string.rep('x', 3) end
test:ok(y1 == 'xxx', 'string.rep() with a number length')
for i = 1, 200 do y1 = string.rep('x', i % 5 + 1) end
test:ok(#y1 == 1, 'string.rep() with a variable length')
local bad1 = false
for _ = 1, 200 do
  if pcall(function() return string.rep('x', {}) end) then bad1 = true end
end
test:ok(not bad1, 'string.rep() with a bad-type length')

local y2
for _ = 1, 200 do y2 = bit.band('3', 1) end
test:ok(y2 == 1, 'bit.band() with a string argument')
for _ = 1, 200 do y2 = bit.tobit('3') end
test:ok(y2 == 3, 'bit.tobit() with a string argument')
local bad2 = false
for _ = 1, 200 do
  if pcall(function() return bit.band({}, 1) end) then bad2 = true end
end
test:ok(not bad2, 'bit.band() with a bad-type argument')

test:done(true)
