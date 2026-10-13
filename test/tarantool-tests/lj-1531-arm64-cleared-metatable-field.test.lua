local tap = require('tap')

-- The test file to demonstrate LuaJIT misbehaviour for the
-- `getmetatable()` on ARM64, where the VM is checked for the
-- non-nil `node.key` instead of the non-nil `node.val` for
-- the metatable.
-- See also: https://github.com/LuaJIT/LuaJIT/issues/1531.
local test = tap.test('lj-1531-arm64-cleared-metatable-field'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(3)

jit.opt.start('hotloop=1')

-- Default amount of iterations for the loop to be compiled.
local N = 4

-- The table is duplicated from the given template with existing
-- key-value node, but with value set to `nil`.
local mt = {__metatable = nil}

local t = setmetatable({}, mt)
local results = {}
for i = 1, N do
  results[i] = getmetatable(t)
end

test:is(results[1], mt, 'correct VM result for getmetatable')
test:is(table.maxn(results), N, 'table filled out correctly')
test:samevalues(results, 'consistent behaviour between JIT and VM')

test:done(true)
