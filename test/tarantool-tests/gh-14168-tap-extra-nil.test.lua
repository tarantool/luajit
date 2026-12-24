-- Test for `nil` values in the `extra` diagnostics of tap.lua.
-- See also: https://github.com/tarantool/tarantool/issues/14168
--
-- Assignment of `nil` to a table field removes the field, so the
-- `got`/`expected`/`unexpected` values were silently
-- lost in the failure output without the patch. The fix stores
-- 'nil' string in case of `nil` value, so it isn't lost.

-- Use the switch to show subtest output. E.g.:
-- GH14168_SHOW_SUB_OUT=1 ctest -R 14168 --output-on-failure
local show_sub_out = os.getenv('GH14168_SHOW_SUB_OUT') == '1'

local tap = require('tap')

-- Each case runs a failing assertion on a detached test object
-- (it is never checked or finished, so it produces no output
-- except the assertion diagnostics itself) and verifies that the
-- `nil` values are shown in the captured output.
local cases = {
  {
    -- tap.lua: `like`, the `got` field.
    name = 'like: got = nil is shown',
    substrs = {'got:\tnil', 'expected:\tERROR'},
    run = function()
      local t = tap.test('like')
      t:plan(1)
      -- `f` must return an error message, but it is nil because
      -- of the logical error.
      local function f() error(nil) end
      local _, err = pcall(f)
      t:like(err, 'ERROR', 'expected ERROR error')
    end,
  },
  {
    -- tap.lua: `unlike`, the `got` field.
    name = 'unlike: got = nil is shown',
    substrs = {'got:\tnil', 'expected:\tnil'},
    run = function()
      local t = tap.test('unlike')
      t:plan(1)
      -- Fails: tostring(nil) is 'nil' and it matches itself.
      t:unlike(nil, 'nil', 'unlike nil')
    end,
  },
  {
    -- tap.lua: `is`, the `got` field.
    name = 'is: got = nil is shown',
    substrs = {'got:\tnil', 'expected:\t42'},
    run = function()
      local t = tap.test('is')
      t:plan(1)
      t:is(nil, 42, 'is nil')
    end,
  },
  {
    -- tap.lua: `is`, the `expected` field.
    name = 'is: expected = nil is shown',
    substrs = {'got:\t42', 'expected:\tnil'},
    run = function()
      local t = tap.test('is')
      t:plan(1)
      t:is(42, nil, 'is expected nil')
    end,
  },
  {
    -- tap.lua: `isnt`, both the `got` and `unexpected` fields.
    name = 'isnt: nil values are shown',
    substrs = {'got:\tnil', 'unexpected:\tnil'},
    run = function()
      local t = tap.test('isnt')
      t:plan(1)
      -- Fails: nil ~= nil is false.
      t:isnt(nil, nil, 'isnt nil')
    end,
  },
  {
    -- tap.lua: `is_deeply`, the number branch (the `expected`
    -- operand is a number, the `got` one is nil).
    name = 'is_deeply: got = nil is shown (number branch)',
    substrs = {'got:\tnil', 'expected:\t0'},
    run = function()
      local t = tap.test('is_deeply')
      t:plan(1)
      t:is_deeply(nil, 0, 'is_deeply nil number')
    end,
  },
  {
    -- tap.lua: `is_deeply`, the non-table branch.
    name = 'is_deeply: expected = nil is shown (non-table branch)',
    substrs = {'got:\tstr', 'expected:\tnil'},
    run = function()
      local t = tap.test('is_deeply')
      t:plan(1)
      t:is_deeply('str', nil, 'is_deeply str nil')
    end,
  },
  {
    -- tap.lua: `is_deeply`, a nil value deep inside a table, the
    -- diagnostics must point at the failing path.
    name = 'is_deeply: expected = nil deep inside is shown',
    substrs = {'got:\t1', 'expected:\tnil', 'path:\tobj.a'},
    run = function()
      local t = tap.test('is_deeply')
      t:plan(1)
      t:is_deeply({a = 1}, {}, 'is_deeply deep nil')
    end,
  },
  -- Regression check.
  {
    name = 'is: false doesn\'t turn into nil (got)',
    substrs = {'got:\tfalse', 'expected:\ttrue'},
    run = function()
      local t = tap.test('is')
      t:plan(1)
      t:is(false, true)
    end,
  },
  {
    name = 'is: false doesn\'t turn into nil (expected)',
    substrs = {'got:\ttrue', 'expected:\tfalse'},
    run = function()
      local t = tap.test('is')
      t:plan(1)
      t:is(true, false)
    end,
  },
  {
    name = 'is_deeply: false doesn\'t turn into nil',
    substrs = {'got:\tfalse', 'expected:\ttrue'},
    run = function()
      local t = tap.test('is_deeply')
      t:plan(1)
      t:is_deeply({a = false}, {a = true})
    end,
  },
}

local test = tap.test('gh-14168-tap-extra-nil')
test:plan(#cases)

-- Run `fn` with the captured output of `io.write` and return it.
-- XXX: tap.lua calls `io.write` with several arguments, so the
-- stub below concatenates all of them.
local function capture(fn)
  local chunks = {}
  local orig_write = io.write
  -- luacheck: ignore 122
  io.write = function(...)
    chunks[#chunks + 1] = table.concat({...})
  end
  local ok, err = pcall(fn)
  -- luacheck: ignore 122
  io.write = orig_write
  if not ok then
    error(err, 0)
  end
  return table.concat(chunks)
end

local function check_output(output, substrs, message)
  local found = true
  for _, substr in ipairs(substrs) do
    found = found and output:find(substr, 1, true) ~= nil
  end
  if show_sub_out then
    for line in output:gmatch('[^\n]+') do
      test:diag('SUB: %s', line)
    end
  end
  test:ok(found, message)
end

for _, case in ipairs(cases) do
  local output = capture(case.run)
  check_output(output, case.substrs, case.name)
end

test:done(true)
