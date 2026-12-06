-- Tests for allocation/store sinking edge paths in src/lj_opt_sink.c.

do --- Sinkable NEWREF and HSTORE
  local x
  for i=1,100 do
    local t = {}
    t.foo = i
    x = t.foo
  end
  assert(x == 100)
end

do --- Non-sinkable CNEWI marks the allocation +ffi
  local ffi = require("ffi")
  local t = {1, 2}
  local c = ffi.new("int", 1)
  for i=1,100 do
    c = ffi.new("int", t[i % 2 + 1])
  end
  assert(tonumber(c) == 1)
end

do --- Sinking is skipped without DCE
  jit.opt.start("-dce")
  local x
  for i=1,100 do local t = {i}; x = t[1] end
  assert(x == 100)
  jit.opt.start("+dce")
end
