local tap = require('tap')
local jutil = require('jit.util')

-- Test file to demonstrate LuaJIT's misleading fallback source
-- name for a stripped bytecode dump loaded from a string.
-- See also: https://github.com/LuaJIT/LuaJIT/issues/1319.

-- Without the patch, when `loadstring()` or `load()` with a
-- string argument is called without a chunk name, the chunk
-- content itself is used as the source name of the loaded chunk.
-- For a stripped bytecode dump, this leads to the bytecode dump
-- being used as its own source name. The patch forces the '=?'
-- chunk name fallback in this case.

local test = tap.test('lj-1319-fallback-src-name-for-stripped-bc')

local errored_chunk_stripped_bytecode = string.dump(function()
  error('ERROR') end, true)

-- The first character in a chunk name may be a special marker:
-- `=` stand for the literal name in the rest of the string.
-- This marker is used by `lj_debug_shortname()` to make
-- shortname, which is used in tracebacks, error messages, etc.
--
-- The test expects undefined chunk name or literal chunk name.
local function check_source(loader, loader_name, chunkname)
  assert(chunkname == nil or chunkname:sub(1, 1) == '=')

  local f = loader(errored_chunk_stripped_bytecode, chunkname)
  local case = loader_name ..
    (chunkname and ' with a chunk name' or ' without a chunk name')

  -- Check source name for stripped bytecode.
  local expected = chunkname or '=?'
  test:is(debug.getinfo(f, 'S').source, expected,
    case .. ': correct source in debug.getinfo')
  test:is(jutil.funcinfo(f).source, expected,
    case .. ': correct source in jit.util.funcinfo')

  -- Check shortened source name for stripped bytecode.
  -- NB: Without the patch `lj_debug_shortname()` returns
  -- '[string "..."]'.
  local expected_short_escaped = chunkname ~= nil and chunkname:sub(2)
    or '%?'
  local error_pattern = expected_short_escaped .. ':%d+: ERROR'
  local ok, err = pcall(f)
  assert(not ok, 'chunk raise an error')
  test:like(err, error_pattern,
    case .. ': correct short source name in error string')
end

test:plan(4 * 3)

check_source(load, 'load', nil)
check_source(load, 'load', '=stub')
check_source(loadstring, 'loadstring', nil)
check_source(loadstring, 'loadstring', '=stub')

test:done(true)
