-- Tests for alias analysis, load/store forwarding and dead-store
-- elimination in src/lj_opt_mem.c.

do --- ALOAD reassoc i-1
  local t = {}
  local x
  for i=1,100 do t[i] = i; x = t[i-1] end
  assert(x == 99)
end

do --- XLOAD reassoc i-1 +ffi
  local ffi = require("ffi")
  local a = ffi.new("int32_t[120]")
  local x
  for i=1,100 do a[i] = i; x = a[i-1] end
  assert(x == 99)
end

do --- TDUP constant key
  local x
  for i=1,100 do local t = {1,2,3}; x = t[1] end
  assert(x == 1)
end

do --- TDUP numeric key
  local x
  for i=1,100 do local t = {[1]=1,[2]=2}; x = t[1] end
  assert(x == 1)
end

do --- TNEW store load
  local x
  for i=1,100 do local t = {}; t[1] = i; x = t[1] end
  assert(x == 100)
end

do --- TDUP existing key HREFK
  local x
  for i=1,100 do local t = {foo=11}; x = t.foo end
  assert(x == 11)
end

do --- TDUP numeric key NEWREF
  local x = 2
  local k = 1
  for i=1,100 do
    local t = {[0]=11}
    t[k] = 22
    x = t[0]
  end
  assert(x == 11)
end

do --- table len with stores
  local t = {}
  local x
  for i=1,100 do t[i] = i; x = #t end
  assert(x == 100)
end

do --- wasnonnil
  local t = {}
  local x = 0
  for i=1,100 do if t[1] then x = x + 1 end; t[1] = i end
  assert(x == 99)
end

do --- wasnonnil nil store
  local t = {}
  local x = 0
  for i=1,100 do
    t[1] = nil
    if t[1] then x = x + 1 end
    t[2] = i
  end
  assert(x == 0)
end

do --- upvalue store load
  local u = 0
  local function set(v) u = v end
  local function get() return u end
  local x
  for i=1,100 do set(i); x = get() end
  assert(x == 100)
end

do --- upvalue different
  local a = 0
  local b = 0
  local function fa() a = a + 1 end
  local function fb() b = b + 2 end
  local x
  for i=1,100 do fa(); fb(); x = a + b end
  assert(x == 300)
end

do --- upvalue redundant store
  local u = 0
  local function set() u = 1; u = 2; return u end
  local x
  for i=1,100 do x = set() end
  assert(x == 2)
end

do --- FSTORE DSE
  local t = {}
  local x
  for i=1,100 do t.x = i; t.x = i + 1; x = t.x end
  assert(x == 101)
end

do --- FLOAD meta
  local mt = {}
  local t = setmetatable({}, mt)
  local x
  for i=1,100 do x = getmetatable(t) end
  assert(x == mt)
end

do --- cdata XSTORE DSE +ffi
  local ffi = require("ffi")
  local a = ffi.new("int32_t[4]")
  local x
  for i=1,100 do a[0] = i; a[0] = i + 1; x = a[0] end
  assert(x == 101)
end

do --- cdata two allocations +ffi
  local ffi = require("ffi")
  local x
  for i=1,100 do
    local a = ffi.new("int32_t", i)
    local b = ffi.new("int32_t", i + 1)
    x = tonumber(a) + tonumber(b)
  end
  assert(x == 201)
end

do --- wasnonnil other key
  local t = {}
  local x = 0
  for i=1,100 do if t[1] then x = x + 1 end; t[2] = nil end
  assert(x == 0)
end

do --- FLOAD meta two tables
  local t1, t2 = {}, {}
  setmetatable(t1, {}); setmetatable(t2, {})
  local x, y
  for i=1,100 do x = getmetatable(t1); y = getmetatable(t2) end
  assert(x ~= y)
end

do --- cdata two arrays +ffi
  local ffi = require("ffi")
  local a = ffi.new("int32_t[1]")
  local b = ffi.new("int32_t[1]")
  local x
  for i=1,100 do a[0] = i; b[0] = i + 1; x = a[0] + b[0] end
  assert(x == 201)
end

do --- XLOAD index mul +ffi
  local ffi = require("ffi")
  local a = ffi.new("int32_t[240]")
  local x
  for i=1,100 do a[i*2] = i; x = a[i*2] end
  assert(x == 100)
end

do --- XLOAD index var +ffi
  local ffi = require("ffi")
  local a = ffi.new("int32_t[240]")
  local j = 1
  local x
  for i=1,100 do a[i+j] = i; x = a[i+j] end
  assert(x == 100)
end

do --- table len numeric key
  local t = {}
  local x
  for i=1,100 do t[1.5] = i; x = #t end
  assert(x == 0)
end
