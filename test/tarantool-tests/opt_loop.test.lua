local tap = require('tap')

-- Tests for loop unrolling edge paths in src/lj_opt_loop.c.

local test = tap.test('opt_loop'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(4)

-- Loop-carried locals are PHI candidates. More than LJ_MAX_PHI
-- (64) of them raises LJ_TRERR_PHIOV.
local n1 = 70
local decl1, init1, body1, sum = {}, {}, {}, {}
for k = 1, n1 do
  decl1[k] = 'a'..k
  init1[k] = tostring(k)
  body1[k] = 'a'..k..' = a'..k..' + 1'
  sum[k] = 'a'..k
end
local f1 = assert(loadstring(
  'local '..table.concat(decl1, ',')..
  ' = '..table.concat(init1, ',')..'\n'..
  'for i = 1, 100 do '..table.concat(body1, ';')..' end\n'..
  'return '..table.concat(sum, '+')..'\n'))
test:ok(f1() == 9485, 'PHI overflow aborts the loop optimization')

jit.opt.start('hotloop=1', 'instunroll=0')
local t = {}
local a2, b2, c = 1, '', t
for _ = 1, 100 do a2, b2, c = b2, c, a2 end
test:ok(c == 1 and a2 == '' and b2 == t,
        'instunroll exhaustion propagates the trace error')
jit.opt.start('hotloop=56', 'instunroll=4')

ffi.cdef[[void *memset(void *s, int c, size_t n);]]
local buf = ffi.new('char[8]')
local a3, b3 = 1, 2
for _ = 1, 100 do
  ffi.C.memset(buf, 0, 4)
  a3, b3 = b3, a3
end
test:ok(a3 == 1 and b3 == 2, 'ORDER IR CARG chain in loop_emit_phi')

local a4 = ffi.new('int16_t[100]', 1)
local n4 = 63
local decl4, init4, body4 = {}, {}, {}
for k = 1, n4 do
  decl4[k] = 'a'..k
  init4[k] = tostring(k)
  body4[k] = 'a'..k..' = a'..k..' + 1'
end
local f4 = assert(loadstring(
  'local a = ...\n'..
  'local '..table.concat(decl4, ',')..
  ' = '..table.concat(init4, ',')..'\n'..
  'for i = 1, 99 do '..table.concat(body4, ';')..
  '; a[i] = a[i] + a[i - 1] end\n'..
  'return a[99]\n'))
test:ok(f4(a4) == 100, 'phiconv PHI overflow')

test:done(true)
