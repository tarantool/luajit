-- Tests for loop unrolling edge paths in src/lj_opt_loop.c.

do --- PHI overflow aborts the loop optimization
  -- Loop-carried locals are PHI candidates. More than LJ_MAX_PHI
  -- (64) of them raises LJ_TRERR_PHIOV.
  local n = 70
  local decl, init, body, sum = {}, {}, {}, {}
  for k = 1, n do
    decl[k] = "a"..k
    init[k] = tostring(k)
    body[k] = "a"..k.."=a"..k.."+1"
    sum[k] = "a"..k
  end
  local f = assert(loadstring(
    "local "..table.concat(decl, ",")..
    " = "..table.concat(init, ",").."\n"..
    "for i=1,100 do "..table.concat(body, ";").." end\n"..
    "return "..table.concat(sum, "+").."\n"))
  assert(f() == 9485)
end

do --- instunroll exhaustion propagates the trace error
  jit.opt.start("hotloop=1", "instunroll=0")
  local t = {}
  local a, b, c = 1, "", t
  for i=1,100 do a, b, c = b, c, a end
  assert(c == 1 and a == "" and b == t)
  jit.opt.start("hotloop=56", "instunroll=4")
end

do --- ORDER IR CARG chain in loop_emit_phi +ffi
  local ffi = require("ffi")
  ffi.cdef[[void *memset(void *s, int c, size_t n);]]
  local buf = ffi.new("char[8]")
  local a, b = 1, 2
  for i=1,100 do
    ffi.C.memset(buf, 0, 4)
    a, b = b, a
  end
  assert(a == 1 and b == 2)
end
