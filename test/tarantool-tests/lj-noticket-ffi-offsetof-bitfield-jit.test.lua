local tap = require('tap')

-- The test file to check JIT compilation of `ffi.offsetof()`
-- for bitfields.
local test = tap.test('lj-noticket-ffi-offsetof-bitfield-jit'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

test:plan(6)

local ffi = require('ffi')

ffi.cdef[[
  struct test {
    int a;
    unsigned b:3;
    unsigned c:1;
  }
]]

jit.opt.start('hotloop=1')

local ct = ffi.typeof('struct test')

local offsets = {}
local bitposes = {}
local bsizes = {}
for i = 1, 4 do
  local offset, bitpos, bsize = ffi.offsetof(ct, 'c')
  offsets[i] = offset
  bitposes[i] = bitpos
  bsizes[i] = bsize
end

test:is(offsets[1], 4, 'correct offset value')
test:is(bitposes[1], 3, 'correct bitpos value')
test:is(bsizes[1], 1, 'correct bsize value')

test:samevalues(offsets, 'consistent offset values between VM and JIT')
test:samevalues(bitposes, 'consistent bitpos values between VM and JIT')
test:samevalues(bsizes, 'consistent bsize values between VM and JIT')

test:done(true)
