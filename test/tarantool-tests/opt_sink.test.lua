local tap = require('tap')

-- Tests for allocation/store sinking edge paths in
-- src/lj_opt_sink.c.

local test = tap.test('opt_sink'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(3)

local x1
for i = 1, 100 do
  local t = {}
  t.foo = i
  x1 = t.foo
end
test:ok(x1 == 100, 'sinkable NEWREF and HSTORE')

local t = {1, 2}
local c = ffi.new('int', 1)
for i = 1, 100 do
  c = ffi.new('int', t[i % 2 + 1])
end
test:ok(tonumber(c) == 1, 'non-sinkable CNEWI marks the allocation')

jit.opt.start('-dce')
local x3
for i = 1, 100 do
  local t3 = {i}
  x3 = t3[1]
end
test:ok(x3 == 100, 'sinking is skipped without DCE')
jit.opt.start('+dce')

test:done(true)
