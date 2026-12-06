local tap = require('tap')

-- Tests for alias analysis, load/store forwarding and dead-store
-- elimination in src/lj_opt_mem.c.

local test = tap.test('opt_mem'):skipcond({
  ['Test requires JIT enabled'] = not jit.status(),
})

local ffi = require('ffi')

test:plan(28)

-- Two stores to the same upvalue with different values, plus a
-- table store to force trace recording. This reaches the
-- redundant store elimination path in lj_opt_dse_ustore().
jit.opt.start('hotloop=1')
local t1_ = {}
local u1 = 0
local function set1(i)
  t1_[i] = i
  u1 = i
  u1 = i + 1
end
for i = 1, 200 do set1(i) end
test:ok(u1 == 201 and t1_[200] == 200, 'USTORE dead-store elimination')
jit.opt.start('hotloop=56')

local t2_ = {}
local x2
for i = 1, 100 do
  t2_[i] = i
  x2 = t2_[i-1]
end
test:ok(x2 == 99, 'ALOAD reassoc i-1')

local a3 = ffi.new('int32_t[120]')
local x3
for i = 1, 100 do
  a3[i] = i
  x3 = a3[i-1]
end
test:ok(x3 == 99, 'XLOAD reassoc i-1')

local x4
for _ = 1, 100 do
  local t = {1, 2, 3}
  x4 = t[1]
end
test:ok(x4 == 1, 'TDUP constant key')

local x5
for _ = 1, 100 do
  local t = {[1] = 1, [2] = 2}
  x5 = t[1]
end
test:ok(x5 == 1, 'TDUP numeric key')

local x6
for i = 1, 100 do
  local t = {}
  t[1] = i
  x6 = t[1]
end
test:ok(x6 == 100, 'TNEW store load')

local x7
for _ = 1, 100 do
  local t = {foo = 11}
  x7 = t.foo
end
test:ok(x7 == 11, 'TDUP existing key HREFK')

local x8 = 2
local k8 = 1
for _ = 1, 100 do
  local t = {[0] = 11}
  t[k8] = 22
  x8 = t[0]
end
test:ok(x8 == 11, 'TDUP numeric key NEWREF')

local t9 = {}
local x9
for i = 1, 100 do
  t9[i] = i
  x9 = #t9
end
test:ok(x9 == 100, 'table len with stores')

local t10 = {}
local x10 = 0
for i = 1, 100 do
  if t10[1] then x10 = x10 + 1 end
  t10[1] = i
end
test:ok(x10 == 99, 'wasnonnil')

local t11 = {}
local x11 = 0
for i = 1, 100 do
  t11[1] = nil
  if t11[1] then x11 = x11 + 1 end
  t11[2] = i
end
test:ok(x11 == 0, 'wasnonnil nil store')

local u12 = 0
local function set12(v) u12 = v end
local function get() return u12 end
local x12
for i = 1, 100 do
  set12(i)
  x12 = get()
end
test:ok(x12 == 100, 'upvalue store load')

local a13 = 0
local b13 = 0
local function fa() a13 = a13 + 1 end
local function fb() b13 = b13 + 2 end
local x13
for _ = 1, 100 do
  fa()
  fb()
  x13 = a13 + b13
end
test:ok(x13 == 300, 'upvalue different')

local u14 = 0
local function set14()
  u14 = 1
  u14 = 2
  return u14
end
local x14
for _ = 1, 100 do x14 = set14() end
test:ok(x14 == 2, 'upvalue redundant store')

local t15 = {}
local x15
for i = 1, 100 do
  t15.x = i
  t15.x = i + 1
  x15 = t15.x
end
test:ok(x15 == 101, 'FSTORE DSE')

local mt = {}
local t16 = setmetatable({}, mt)
local x16
for _ = 1, 100 do x16 = getmetatable(t16) end
test:ok(x16 == mt, 'FLOAD meta')

local a17 = ffi.new('int32_t[4]')
local x17
for i = 1, 100 do
  a17[0] = i
  a17[0] = i + 1
  x17 = a17[0]
end
test:ok(x17 == 101, 'cdata XSTORE DSE')

local x18
for i = 1, 100 do
  local a = ffi.new('int32_t', i)
  local b = ffi.new('int32_t', i + 1)
  x18 = tonumber(a) + tonumber(b)
end
test:ok(x18 == 201, 'cdata two allocations')

local t19 = {}
local x19 = 0
for _ = 1, 100 do
  if t19[1] then x19 = x19 + 1 end
  t19[2] = nil
end
test:ok(x19 == 0, 'wasnonnil other key')

local t1, t2 = {}, {}
setmetatable(t1, {})
setmetatable(t2, {})
local x20, y
for _ = 1, 100 do
  x20 = getmetatable(t1)
  y = getmetatable(t2)
end
test:ok(x20 ~= y, 'FLOAD meta two tables')

local a21 = ffi.new('int32_t[1]')
local b21 = ffi.new('int32_t[1]')
local x21
for i = 1, 100 do
  a21[0] = i
  b21[0] = i + 1
  x21 = a21[0] + b21[0]
end
test:ok(x21 == 201, 'cdata two arrays')

local a22 = ffi.new('int32_t[240]')
local x22
for i = 1, 100 do
  a22[i*2] = i
  x22 = a22[i*2]
end
test:ok(x22 == 100, 'XLOAD index mul')

local a23 = ffi.new('int32_t[240]')
local j = 1
local x23
for i = 1, 100 do
  a23[i+j] = i
  x23 = a23[i+j]
end
test:ok(x23 == 100, 'XLOAD index var')

local t24 = {}
local x24
for i = 1, 100 do
  t24[1.5] = i
  x24 = #t24
end
test:ok(x24 == 0, 'table len numeric key')

local x25
for _ = 1, 100 do
  local t = {1.5}
  x25 = t[1]
end
test:ok(x25 == 1.5, 'TDUP constant key with number value')

local x26
for _ = 1, 100 do
  local t = {'s'}
  x26 = t[1]
end
test:ok(x26 == 's', 'TDUP constant key with string value')

local k1, k2 = 2.5, 3.5
local x27
for i = 1, 100 do
  local t = {}
  t[k1] = i
  x27 = t[k2]
end
test:ok(x27 == nil, 'HREF numeric key with NEWREF conflict')

local k28 = 2.5
local x28
for i = 1, 100 do
  local t = {}
  t[k28] = i
  x28 = t[k28]
end
test:ok(x28 == 100, 'HREF numeric key with same-key NEWREF')

test:done(true)
