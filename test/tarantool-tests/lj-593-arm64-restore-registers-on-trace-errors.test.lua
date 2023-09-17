local tap = require('tap')

-- luacheck: push no max_comment_line_length
--
-- The test file to demonstrate the incorrect restoration of
-- special VM registers (`TISNUM`, `TISNUMhi`, `TISNIL`) when
-- exiting from the trace with an error.
--
-- See also:
-- https://github.com/LuaJIT/LuaJIT/issues/593#issuecomment-1722308737
--
-- luacheck: pop
local test  = tap.test('lj-593-arm64-restore-registers-on-trace-errors')

test:plan(3)

-- Use recursive calls with many arguments to spoil the registers
-- on a trace. This particular number of arguments force using
-- `x24` (`TISNUM`) on a trace.
local function recursive_stkov(n, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11,
                               a12, a13, a14, a15, a16, a17, a18, a19, a20, a21,
                               a22, a23, a24, a25, a26, a27, a28)
  -- Prevent tail call.
  return 1 + recursive_stkov(n + 1, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10,
                             a11, a12, a13, a14, a15, a16, a17, a18, a19, a20,
                             a21, a22, a23, a24, a25, a26, a27, a28)
end

-- SLOAD of a table pointer occupies the GP register.
-- Use an additional parameter to force occupying the `x24` with
-- specific garbage value.
local trash = {}
for i = 1, debug.getinfo(recursive_stkov, 'u').nparams do
  trash[i] = {}
end

-- Call to raise an error on a trace with spoiling registers.
pcall(recursive_stkov, 1, unpack(trash))

-- Check registers before any calls for simplicity.

-- Check `TISNUM`. The `2` number is special: `BC_KSHORT` adds the
-- numeric integer constant to the `TISNUM`. Hence, the value
-- should be small enough to avoid overflow to the number
-- representation.
-- XXX: This particular value leads to the 'nil' result of the
-- `type()` call before the patch.
local tisnum = type(2) == 'number'
-- Check `TISNUMhi`.
local tisnumhi = 2 == 2
-- Check `TISNIL`.
local tisnil = trash.nilv == nil

test:ok(tisnum, 'Correct TISNUM value after the on-trace error')
test:ok(tisnumhi, 'Correct TISNUMhi value after the on-trace error')
test:ok(tisnil, 'Correct TISNIL value after the on-trace error')

test:done(true)
