local tap = require('tap')

-- Tests for kfold_strref_snew() in src/lj_opt_fold.c.

local test = tap.test('opt_fold_kfold_strref_snew'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(2)

local s = 'hello world'
local y
for i = 1, 200 do
  local p = i % 5 + 1
  local sub = string.sub(s, p, p + 2)
  y = string.byte(sub, 1)
end
test:ok(y == string.byte('hello world', 200 % 5 + 1),
        'string.byte() of a substring')

for i = 1, 200 do
  local p = i % 5 + 1
  local sub = string.sub(s, p, p + 2)
  y = string.byte(sub, p)
end
test:ok(y == string.byte(string.sub(s, 200 % 5 + 1, 200 % 5 + 3),
                         200 % 5 + 1),
        'string.byte() of a substring with a variable offset')

test:done(true)
