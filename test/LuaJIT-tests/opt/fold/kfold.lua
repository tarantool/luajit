-- Tests for the constant folding and algebraic simplification rules in
-- src/lj_opt_fold.c.
--
-- Every block keeps the IR shape that the rule under test requires.  Most
-- rules do not fire for loop-invariant constants, because the JIT folds
-- those earlier, so the tests derive operands from the loop counter and use
-- CNEWI-boxed 64-bit integers for the int64 rules.
--
-- Rules that are not reachable from Lua on x86-64:
--   * kfold_ldexp: recff_math_ldexp() converts the exponent to a number, so
--     the LDEXP KNUM KINT shape never appears.
--   * kfold_intcomp UGE and kfold_int64comp GE/UGE/UGT: FFI comparisons are
--     canonicalized to LT/LE/ULT/ULE and IR_UGE is never emitted.
--   * kfold_strcmp with two constant operands: the recorder does not emit
--     lj_str_cmp for a constant/constant comparison.
--   * kfold_intop IR_NEG: only the unified-rotate path on ARM/MIPS/PPC
--     (LJ_TARGET_UNIFYROT) emits NEG with a KINT operand.
--   * simplify_intmul_k with k == 0 in single-number mode: Lua integer
--     multiplication is not narrowed to MULOV there, so only the dual-number
--     build reaches it (the a * 0 case in int vla +ffi).
--   * simplify_intmul_k32 with a negative constant: ffi.fill() and VLA sizes
--     provide positive multipliers only.
--   * simplify_conv_sext RETRYFOLD on non-x64: the x64 build returns LEFTER.
--   * lj_assertJ() default arms in kfold_intcomp/int64comp/int64comp0.
--
-- Note: ffi.fill() with a constant length below 8 uses the 32-bit MUL path
-- on x86-64 as well, so kfold_intop(IR_MUL) and simplify_intmul_k32() are
-- reachable there.
--
-- simplify_conv_i64_num's final return NEXTFOLD is not executable in the
-- x86-64 build (GCC elides it), so it cannot be covered.
--
-- The following load rules only have the JIT_F_OPT_FOLD == 0 branch
-- uncovered.  It is unreachable from Lua: disabling FOLD prevents the fold
-- engine from invoking these rules, so the check is purely defensive.
--
--   fload_tab_tnew_asize, fload_tab_tnew_hmask,
--   fload_tab_tdup_asize, fload_tab_tdup_hmask,
--   fload_str_len_kgc, fload_str_len_tostr,
--   fload_cdata_typeid_kgc, fload_cdata_int64_kgc,
--   fload_cdata_ptr_int64_cnew
--
-- The kfold_intovarith overflow FAILFOLD, kfold_fpcall1 non-NUM return and
-- merge_eqne_snew_kgc non-STRREF SNEW branches are also not reachable from
-- Lua: the recorder does not emit the required IR.

local bit = require("bit")
local ffi = require("ffi")

do --- operators
  local y = 0
  for i=1,100 do local a, b = 23, 11; y = a+b end; assert(y == 23+11)
  for i=1,100 do local a, b = 23, 11; y = a-b end; assert(y == 23-11)
  for i=1,100 do local a, b = 23, 11; y = a*b end; assert(y == 23*11)
  for i=1,100 do local a, b = 23, 11; y = a/b end; assert(y == 23/11)
  for i=1,100 do local a, b = 23, 11; y = a%b end; assert(y == 23%11)
  for i=1,100 do local a, b = 23, 11; y = a^b end; assert(y == 23^11)

  for i=1,100 do local a, b = 23.5, 11.5; y = a+b end; assert(y == 23.5+11.5)
  for i=1,100 do local a, b = 23.5, 11.5; y = a-b end; assert(y == 23.5-11.5)
  for i=1,100 do local a, b = 23.5, 11.5; y = a*b end; assert(y == 23.5*11.5)
  for i=1,100 do local a, b = 23.5, 11.5; y = a/b end; assert(y == 23.5/11.5)
  for i=1,100 do local a, b = 23.5, 11.5; y = a%b end; assert(y == 23.5%11.5)
end

do --- abs
  local y = 0
  for i=1,100 do local a=23; y = math.abs(a) end; assert(y == math.abs(23))
  for i=1,100 do local a=-23; y = math.abs(a) end; assert(y == math.abs(-23))
  for i=1,100 do local a=23.5; y = math.abs(a) end; assert(y == math.abs(23.5))
  for i=1,100 do local a=-23.5; y = math.abs(a) end; assert(y==math.abs(-23.5))
  for i=1,100 do local a=-2^31; y = math.abs(a) end; assert(y==math.abs(-2^31))
end

do --- atan2 ldexp
  local y = 0
  for i=1,100 do local a, b = 23, 11; y = math.atan2(a, b) end
  assert(y == math.atan2(23, 11))
  for i=1,100 do local a, b = 23, 11; y = math.ldexp(a, b) end
  assert(y == math.ldexp(23, 11))
end

do --- minmax
  local y = 0
  for i=1,100 do local a, b = 23, 11; y = math.min(a, b) end
  assert(y == math.min(23, 11))
  for i=1,100 do local a, b = 23, 11; y = math.max(a, b) end
  assert(y == math.max(23, 11))
  for i=1,100 do local a, b = 23.5, 11.5; y = math.min(a, b) end
  assert(y == math.min(23.5, 11.5))
  for i=1,100 do local a, b = 23.5, 11.5; y = math.max(a, b) end
  assert(y == math.max(23.5, 11.5))
  for i=1,100 do local a, b = 11, 23; y = math.min(a, b) end
  assert(y == math.min(11, 23))
  for i=1,100 do local a, b = 11, 23; y = math.max(a, b) end
  assert(y == math.max(11, 23))
  for i=1,100 do local a, b = 11.5, 23.5; y = math.min(a, b) end
  assert(y == math.min(11.5, 23.5))
  for i=1,100 do local a, b = 11.5, 23.5; y = math.max(a, b) end
  assert(y == math.max(11.5, 23.5))
end

do --- floorceil
  local y = 0
  for i=1,100 do local a=23; y=math.floor(a) end assert(y==math.floor(23))
  for i=1,100 do local a=23.5; y=math.floor(a) end assert(y==math.floor(23.5))
  for i=1,100 do local a=-23; y=math.floor(a) end assert(y==math.floor(-23))
  for i=1,100 do local a=-23.5; y=math.floor(a) end assert(y==math.floor(-23.5))
  for i=1,100 do local a=-0; y=math.floor(a) end assert(y==math.floor(-0))
  for i=1,100 do local a=23; y=math.ceil(a) end assert(y==math.ceil(23))
  for i=1,100 do local a=23.5; y=math.ceil(a) end assert(y==math.ceil(23.5))
  for i=1,100 do local a=-23; y=math.ceil(a) end assert(y==math.ceil(-23))
  for i=1,100 do local a=-23.5; y=math.ceil(a) end assert(y==math.ceil(-23.5))
  for i=1,100 do local a=-0; y=math.ceil(a) end assert(y==math.ceil(-0))
end

do --- sqrt exp log trig
  local y = 0
  for i=1,100 do local a=23; y=math.sqrt(a) end assert(y==math.sqrt(23))
  for i=1,100 do local a=23; y=math.exp(a) end assert(y==math.exp(23))
  for i=1,100 do local a=23; y=math.log(a) end assert(y==math.log(23))
  for i=1,100 do local a=23; y=math.log10(a) end assert(y==math.log10(23))
  for i=1,100 do local a=23; y=math.sin(a) end assert(y==math.sin(23))
  for i=1,100 do local a=23; y=math.cos(a) end assert(y==math.cos(23))
  for i=1,100 do local a=23; y=math.tan(a) end assert(y==math.tan(23))
end

do --- exp -luajit==2.0
  assert((10^-2 - 0.01) == 0)
end

------------------------------------------------------------------
-- Additional coverage tests.
------------------------------------------------------------------

do --- bit ops
  local y = 0
  for i=1,100 do local a = 23; y = bit.bnot(bit.bnot(a)) end; assert(y == 23)
  y = 0
  for i=1,100 do local a = 23; y = bit.bxor(a, a) end; assert(y == 0)
  for i=1,200 do local a = i + 0.5; y = -(-a) end; assert(math.abs(y - 200.5) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = bit.bnot(bit.bnot(i)) end; assert(y == 200)
  for i=1,200 do local a = 0x12345678; y = bit.bswap(bit.bswap(a)) end; assert(y == 0x12345678)
  for i=1,200 do local a = i; y = a - a end; assert(y == 0)
  for i=1,200 do local x = bit.band(i, 255); y = math.min(x, x) end
  assert(y == bit.band(200, 255))
  for i=1,200 do local x = bit.band(i, 255); y = bit.band(x, x) end
  assert(y == bit.band(200, 255))
  for i=1,200 do
    local x = bit.band(i, 255)
    local z = bit.band(i + 1, 255)
    y = bit.band(bit.band(x, z), x)
  end
  assert(y == bit.band(bit.band(bit.band(200,255), bit.band(201,255)), bit.band(200,255)))
  for i=1,200 do
    local x = bit.band(i, 255)
    local z = bit.band(i + 1, 255)
    y = bit.bxor(bit.bxor(x, z), z)
  end
  assert(y == bit.band(200, 255))
end

do --- bit ops with constants
  local y = 0
  for i=1,100 do local a = i; y = bit.band(bit.bor(a, 0xf0), 0x0f) end; assert(y == 4)
  for i=1,100 do local a = i; y = bit.bor(bit.band(a, -256), 0xff) end; assert(y == 255)
  for i=1,200 do local a = bit.band(i, 255); y = bit.bor(a, 0) end; assert(y == bit.band(200, 255))
  for i=1,200 do local a = bit.band(i, 255); y = bit.bor(a, -1) end; assert(y == -1)
  for i=1,200 do y = i + 0 end
  assert(y == 200)
  for i=1,200 do y = i * 1 end
  assert(y == 200)
  for i=1,200 do y = i * 0 end
  assert(y == 0)
  for i=1,200 do y = i * 2 end
  assert(y == 400)
  for i=1,200 do local s = i % 32; y = bit.lshift(0, s) end
  assert(y == 0)
  for i=1,200 do local s = i % 32; y = bit.arshift(-1, s) end
  assert(y == -1)
  for i=1,200 do y = 0 % i end
  assert(y == 0)
  for i=1,200 do local x = bit.band(i, 255); y = math.max(math.max(x, 10), 20) end
  assert(y == math.max(math.max(bit.band(200, 255), 10), 20))
  for i=1,200 do local x = bit.band(i, 255); y = math.max(math.max(x, 20), 10) end
  assert(y == math.max(math.max(bit.band(200, 255), 20), 10))
  for i=1,200 do local a = bit.band(i, 255); local b = bit.band(i + 1, 15); y = bit.lshift(bit.band(a, b), 3) end
  assert(y == bit.lshift(bit.band(bit.band(200, 255), bit.band(201, 15)), 3))
end

do --- shifts
  local y = 0
  for i=1,100 do local a = 2; y = bit.arshift(-1, a) end; assert(y == -1)
  for i=1,100 do local a = 2; y = bit.rol(-1, a) end; assert(y == -1)
  for i=1,100 do local a = 2; y = bit.ror(-1, a) end; assert(y == -1)
  for i=1,200 do local a = i; y = bit.lshift(a, 33) end; assert(y == bit.lshift(200, 33))
  for i=1,200 do local a = i; y = bit.rshift(a, 35) end; assert(y == bit.rshift(200, 35))
  for i=1,200 do local a = bit.bxor(i, -1); y = bit.arshift(a, 35) end; assert(y == bit.arshift(bit.bxor(200, -1), 35))
  for i=1,200 do local x = bit.band(i, 255); y = bit.lshift(bit.lshift(x, 16), 16) end
  assert(y == 0)
  for i=1,200 do local x = bit.band(i, 255); y = bit.arshift(bit.arshift(x, 16), 16) end
  assert(y == bit.arshift(bit.arshift(bit.band(200,255), 16), 16))
  for i=1,200 do local x = bit.band(i, 255); y = bit.rol(bit.rol(x, 16), 16) end
  assert(y == bit.rol(bit.rol(bit.band(200,255), 16), 16))
  for i=1,200 do local x = bit.band(i, 255); local s = i % 8; y = bit.lshift(bit.lshift(x, s), 3) end
  assert(y == bit.lshift(bit.lshift(bit.band(200,255), 200%8), 3))
end

do --- float arithmetic
  local y
  for i=1,200 do local a, b = i + 0.5, (i+1) + 0.5; y = (-a) * (-b) end
  assert(math.abs(y - (200.5 * 201.5)) < 1e-10)
  for i=1,200 do local a, b = i + 0.5, (i+1) + 0.5; y = (-a) / (-b) end
  assert(math.abs(y - (200.5 / 201.5)) < 1e-10)
  for i=1,200 do local a, b = i + 0.5, 2.5; y = (-a) + b end
  assert(math.abs(y - (-200.5 + 2.5)) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = a - 0.0 end
  assert(math.abs(y - 200.5) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = (-a) - 5.0 end
  assert(math.abs(y - (-200.5 - 5.0)) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = a * 1.0 end
  assert(math.abs(y - 200.5) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = a / 1.0 end
  assert(math.abs(y - 200.5) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = (-a) * 2.0 end
  assert(math.abs(y - (-200.5 * 2.0)) < 1e-10)
  for i=1,200 do local a, b = i + 0.5, i + 1.5; y = a + (-b) end
  assert(y == -1.0)
  for i=1,200 do local a, b = i + 0.5, i + 1.5; y = a - (-b) end
  assert(y == 402.0)
  for i=1,200 do local a = i + 0.5; y = a * (-1.0) end
  assert(y == -200.5)
  for i=1,200 do local a, b, c = i+0.5, i+1.5, i+2.5; y = a-(b-c) end
  assert(math.abs(y - (200.5-(201.5-202.5))) < 1e-9)
  for i=1,200 do local a, b, c = i+0.5, i+1.5, i+2.5; y = (a-b)-c end
  assert(math.abs(y - ((200.5-201.5)-202.5)) < 1e-9)
end

do --- float math
  local y
  for i=1,200 do local a = i + 0.5; y = a ^ 0 end; assert(y == 1.0)
  for i=1,200 do local a = i + 0.5; y = a ^ 1 end; assert(math.abs(y - 200.5) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = a ^ 2 end; assert(math.abs(y - (200.5 * 200.5)) < 1e-10)
  local t = {[1] = -23.5}
  for i=1,200 do y = math.abs(math.abs(t[1])) end; assert(math.abs(y - 23.5) < 1e-10)
  local t = {[1] = 23.5}
  for i=1,200 do y = math.abs(-tonumber(t[1])) end; assert(math.abs(y - 23.5) < 1e-10)
  for i=1,200 do y = math.floor(math.floor(i + 0.5)) end
  assert(y == 200)
  for i=1,200 do y = math.ceil(math.ceil(i - 0.5)) end
  assert(y == 200)
  for i=1,200 do local a = i + 0.5; y = math.floor(math.sqrt(a)) end
  assert(y == math.floor(math.sqrt(200.5)))
end

do --- float misc
  local x, k, t = 0, 1.5, {1, [1.5] = 2}
  for i=1,200 do x = x + t[k]; k = k == 1 and 1.5 or 1 end
  assert(x == 300)
  local y
  for i=1,200 do local a, b = i + 0.5, i + 1.5; y = math.atan2(a, b) end
  assert(math.abs(y - math.atan2(200.5, 201.5)) < 1e-9)
end

do --- fpcall2 atan2 const
  local y
  for i=1,200 do
    local a = i + 0.5
    y = math.atan2(1.5, a)
  end
  assert(math.abs(y - math.atan2(1.5, 200.5)) < 1e-9)
end

do --- loop phi dropleft
  local t = {1.5}
  local a = t[1]
  local y
  for i=1,200 do a = -a; y = math.abs(a) end
  assert(math.abs(y - 1.5) < 1e-10)
end

do --- loop phi leftleft
  local x = 0
  local y
  for i=1,200 do x = bit.bnot(x); y = bit.bnot(x) end
  assert(y == -1)
end

do --- loop phi numadd negx
  local b = 1.5
  local y
  for i=1,200 do b = -b; y = (-b) + 2.5 end
  assert(math.abs(y - 1.0) < 1e-10)
end

do --- loop phi numadd xneg
  local a = 2.5
  local b = 1.5
  local y
  for i=1,200 do b = -b; y = a + (-b) end
  assert(math.abs(y - 1.0) < 1e-10)
end

do --- integer comparisons +ffi
  local y = 0
  for i=1,200 do if bit.band(i, 0xffffffff) >= 0 then y = y + 1 end end; assert(y == 200)
  y = 0
  for i=1,200 do
    local a = ffi.new("int64_t", 23)
    local b = ffi.new("int64_t", 11)
    if a >= b then y = y + 1 end
  end
  assert(y == 200)
  y = 0
  for i=1,200 do
    local a = ffi.new("uint64_t", 23)
    local b = ffi.new("uint64_t", 11)
    if a >= b then y = y + 1 end
  end
  assert(y == 200)
  y = 0
  for i=1,200 do
    local a = ffi.new("int64_t", -5)
    local z = ffi.new("int64_t", 0)
    if a >= z then y = y + 1 end
  end
  assert(y == 0)
  y = 0
  for i=1,200 do
    local a = ffi.new("uint64_t", 5)
    local z = ffi.new("uint64_t", 0)
    if a >= z then y = y + 1 end
  end
  assert(y == 200)
  y = 0
  for i=1,200 do
    local a = ffi.new("uint32_t", 1)
    local b = ffi.new("uint32_t", 2)
    if a < b then y = y + 1 end
  end
  assert(y == 200)
  local t = ffi.new("uint64_t[1]", 23)
  y = 0
  for i=1,200 do if t[0] >= 0 then y = y + 1 end end
  assert(y == 200)
end

do --- int64 bit ops +ffi
  local y
  for i=1,100 do local a = ffi.new("int64_t", 0xaa); local b = ffi.new("int64_t", 0x55); y = tonumber(bit.band(a, b)) end; assert(y == 0)
  for i=1,100 do local a = ffi.new("int64_t", 0xaa); local b = ffi.new("int64_t", 0x55); y = tonumber(bit.bor(a, b)) end; assert(y == 0xff)
  for i=1,100 do local a = ffi.new("int64_t", 0xaa); local b = ffi.new("int64_t", 0x55); y = tonumber(bit.bxor(a, b)) end; assert(y == 0xff)
  for i=1,200 do
    local a = ffi.new("int64_t", 23)
    y = tonumber(bit.bnot(a))
  end
  assert(y == -24)
  for i=1,200 do
    local a = ffi.new("int64_t", 1)
    y = tonumber(bit.bswap(a))
  end
  assert(y == 72057594037927936)
  for i=1,200 do
    local a = ffi.new("uint64_t", i)
    -- 2^63 is exactly representable and fits in uint64_t, so this is
    -- portable (0xffffffffffffffff as a double is 2^64 and overflows).
    y = tonumber(bit.band(bit.bor(a, 1), 0x8000000000000000))
  end
  assert(y == 0)
end

do --- ffi fill +ffi
  local b = ffi.new("uint8_t[8]")
  -- A constant fill value folds MUL KINT KINT in crec_fill().
  for i=1,200 do ffi.fill(b, 4, 0x12) end
  assert(b[0] == 0x12 and b[3] == 0x12)
  -- A variable fill value reaches simplify_intmul_k32().
  for i=1,200 do ffi.fill(b, 4, i) end
  assert(b[0] == 200 and b[3] == 200)
end

do --- int64 rotate +ffi
  local y
  for i=1,200 do local a = ffi.new("int64_t", i); y = tonumber(bit.rol(a, 1)) end
  assert(y == tonumber(bit.rol(ffi.new("int64_t", 200), 1)))
end

do --- int64 arithmetic +ffi
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", i)
    local z = ffi.new("int64_t", 0)
    y = tonumber(a - z)
  end
  assert(y == 200)
  for i=1,200 do
    local a = ffi.new("int64_t", i)
    local k = ffi.new("int64_t", 5)
    y = tonumber(a - k)
  end
  assert(y == 195)
  for i=1,200 do
    local a = ffi.new("int64_t", 23)
    local b = ffi.new("int64_t", 11)
    y = tonumber(a / b)
  end
  assert(y == 2)
  for i=1,200 do
    local a = ffi.new("int64_t", 23)
    local b = ffi.new("int64_t", 11)
    y = tonumber(a % b)
  end
  assert(y == 1)
  for i=1,200 do
    local a = ffi.new("uint64_t", 23)
    local b = ffi.new("uint64_t", 11)
    y = tonumber(a / b)
  end
  assert(y == 2)
  for i=1,200 do
    local a = ffi.new("uint64_t", 23)
    local b = ffi.new("uint64_t", 11)
    y = tonumber(a % b)
  end
  assert(y == 1)
  for i=1,200 do
    local a = ffi.new("int64_t", 2)
    local b = ffi.new("int64_t", 3)
    y = tonumber(a ^ b)
  end
  assert(y == 8)
  for i=1,200 do
    local a = ffi.new("uint64_t", 2)
    local b = ffi.new("uint64_t", 3)
    y = tonumber(a ^ b)
  end
  assert(y == 8)
  for i=1,200 do local a = ffi.new("int64_t", i); y = tonumber(a * 0LL) end; assert(y == 0)
  for i=1,200 do local a = ffi.new("int64_t", i); y = tonumber(a * 1LL) end; assert(y == 200)
  for i=1,200 do local a = ffi.new("int64_t", i); y = tonumber(a * 2LL) end; assert(y == 400)
  for i=1,200 do local a = ffi.new("int64_t", i); y = tonumber(a * 3LL) end; assert(y == 600)
end

do --- int64 sub cancel +ffi
  local y
  for i=1,200 do local a = ffi.new("int64_t", i*7%97); y = 0 - a end
  assert(tonumber(y) == -42)
  for i=1,200 do
    local a = ffi.new("int64_t", i*7%97)
    local b = ffi.new("int64_t", i*13%89)
    y = a - (a - b)
  end
  assert(tonumber(y) == 19)
end

do --- int64 left cancel +ffi
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", i*7%97)
    local b = ffi.new("int64_t", i*13%89)
    y = (a - b) - a
  end
  assert(tonumber(y) == -19)
end

do --- int32 sext add +ffi
  local y
  for i=1,200 do
    local a = ffi.new("int32_t", i)
    local b = ffi.new("int32_t", i+1)
    y = (a - b) - a
  end
  assert(tonumber(y) == -201)
end

do --- int64 addadd cancel +ffi
  local y
  -- (i + j1) - (i + j2)
  for i=1,200 do
    local j1 = ffi.new("int64_t", i*7%97)
    local j2 = ffi.new("int64_t", i*13%89)
    local k  = ffi.new("int64_t", i*17%83)
    y = (k + j1) - (k + j2)
  end
  assert(tonumber(y) == 23)
  -- (i + j1) - (j2 + i)
  for i=1,200 do
    local j1 = ffi.new("int64_t", i*7%97)
    local k  = ffi.new("int64_t", i*17%83)
    local j2 = ffi.new("int64_t", i*13%89)
    y = (k + j1) - (j2 + k)
  end
  assert(tonumber(y) == 23)
  -- (j1 + i) - (i + j2)
  for i=1,200 do
    local j2 = ffi.new("int64_t", i*13%89)
    local k  = ffi.new("int64_t", i*17%83)
    local j1 = ffi.new("int64_t", i*7%97)
    y = (j1 + k) - (k + j2)
  end
  assert(tonumber(y) == 23)
  -- (j1 + i) - (j2 + i)
  for i=1,200 do
    local k  = ffi.new("int64_t", i*17%83)
    local j1 = ffi.new("int64_t", i*7%97)
    local j2 = ffi.new("int64_t", i*13%89)
    y = (j1 + k) - (j2 + k)
  end
  assert(tonumber(y) == 23)
end

do --- int vla +ffi
  local y
  for i=1,200 do
    local n = bit.band(i, 255) + 1
    local a = ffi.new("char[?]", n)
    y = ffi.sizeof(a)
  end
  assert(y == 201)
  for i=1,200 do
    local n = bit.band(i, 255) + 1
    local a = ffi.new("short[?]", n)
    y = ffi.sizeof(a)
  end
  assert(y == 402)
  -- k == 0 is reachable only in dual-number mode.
  for i=1,200 do
    local a = bit.band(i, 255)
    y = a * 0
  end
  assert(y == 0)
end

do --- int64 comparisons +ffi
  local y = 0
  for i=1,100 do local a = ffi.new("int64_t", 23); local b = ffi.new("int64_t", 11); if a > b then y = y + 1 end end; assert(y == 100)
  for i=1,100 do local a = ffi.new("int64_t", 23); local b = ffi.new("int64_t", 23); if a == b then y = y + 1 end end; assert(y == 200)
  y = 0
  for i=1,100 do
    local a = ffi.new("uint64_t", 23)
    local b = ffi.new("uint64_t", 11)
    if a > b then y = y + 1 end
  end; assert(y == 100)
  local a = ffi.new("int64_t", 23)
  y = 0
  for i=1,200 do if a <= a then y = y + 1 end end
  assert(y == 200)
end

do --- nummuldiv extreme exponent
  local y
  for i=1,200 do y = (i + 0.5) / 0x1p1023 end
  assert(y == 200.5 / 0x1p1023)
end

do --- reassoc dup right
  local bit = require("bit")
  local y
  for i=1,200 do
    local a = bit.band(i, 15)
    local b = bit.band(i + 1, 15)
    y = bit.band(bit.band(a, b), b)
  end
  assert(y == 8)
end

do --- reassoc bxor right
  local bit = require("bit")
  local y
  for i=1,200 do
    local a = bit.band(i, 15)
    local b = bit.band(i + 1, 15)
    y = bit.bxor(bit.bxor(a, b), b)
  end
  assert(y == 8)
end

do --- reassoc bxor order
  local bit = require("bit")
  local y
  for i=1,200 do
    local a = bit.band(i, 15)
    local b = bit.band(i + 1, 15)
    y = bit.bxor(bit.bxor(a, b), a)
  end
  assert(y == 9)
end

do --- reassoc bxor phi
  local bit = require("bit")
  local y
  local a = 0
  for i=1,200 do
    local b = bit.bxor(a, 1)
    a = b
    y = bit.bxor(b, 2)
  end
  assert(y == 2)
end

do --- reassoc bxor no cancel
  local bit = require("bit")
  local y
  for i=1,200 do
    local a = bit.band(i, 15)
    local b = bit.band(i + 1, 15)
    local c = bit.band(i + 2, 15)
    y = bit.bxor(bit.bxor(a, b), c)
  end
  assert(y == bit.bxor(bit.bxor(8, 9), 10))
end

do --- reassoc shift overflow 64 +ffi
  local ffi = require("ffi")
  local bit = require("bit")
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", i)
    y = tonumber(bit.lshift(bit.lshift(a, 32), 32))
  end
  assert(y == 0)
end

do --- reassoc minmax variable
  local bit = require("bit")
  local y
  for i=1,200 do
    local x = bit.band(i, 15)
    local z = bit.band(i + 1, 15)
    y = math.min(math.min(x, z), 10)
  end
  assert(y == 8)
end

do --- andor k64 variable +ffi
  local ffi = require("ffi")
  local bit = require("bit")
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", i)
    local b = ffi.new("int64_t", i + 1)
    y = tonumber(bit.band(bit.bor(a, b), 0xffLL))
  end
  assert(y == 201)
end

do --- andor k64 bor +ffi
  local ffi = require("ffi")
  local bit = require("bit")
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", i)
    y = tonumber(bit.bor(bit.band(a, 0xffff0000LL), 0x0000ffffLL))
  end
  assert(y == 65535)
end

do --- comm equal +ffi
  local ffi = require("ffi")
  local a = ffi.new("int64_t", 23)
  local y = 0
  for i=1,200 do if a == a then y = y + 1 end end
  assert(y == 200)
end

do --- comm bxor 64 +ffi
  local ffi = require("ffi")
  local bit = require("bit")
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", i)
    y = tonumber(bit.bxor(a, a))
  end
  assert(y == 0)
end

do --- fload str len tostr int
  local y
  for i=1,200 do local s = tostring(i); y = #s end
  assert(y == 3)
end

do --- fwd sload vararg
  local function f(...)
    local y
    for i=1,200 do y = select("#", ...) end
    return y
  end
  assert(f(1, 2, 3) == 3)
end

do --- ffi conversions +ffi
  local y
  for i=1,200 do local a = i; y = tonumber(ffi.cast("int32_t", ffi.cast("int64_t", a))) end; assert(y == 200)
  for i=1,200 do
    local a = ffi.new("uint32_t", 0x80000000)
    y = tonumber(a)
  end
  assert(y == 2147483648.0)
  for i=1,200 do
    local a = ffi.new("uint32_t", i)
    y = math.floor(tonumber(a))
  end
  assert(y == 200)
  for i=1,200 do
    local a = ffi.new("int16_t", -2)
    y = tonumber(a)
  end
  assert(y == -2)
  for i=1,200 do
    local a = ffi.new("int64_t", 0x123456789ABC)
    y = tonumber(ffi.cast("int32_t", a))
  end
  assert(y == tonumber(ffi.cast("int32_t", ffi.new("int64_t", 0x123456789ABC))))
  for i=1,200 do
    local a = ffi.new("uint16_t", 0xFFFF)
    y = tonumber(a)
  end
  assert(y == 0xFFFF)
  -- A CNEWI-boxed int64 is immediately truncated back to int32/uint32.
  -- fload_cdata_int64_cnew folds the FLOAD back to the inner CONV, so
  -- fold_simplify_conv_int_i64 sees CONV(CONV).
  local ffi = require("ffi")
  local bit = require("bit")
  local y1, y2, y3 = 0, 0, 0
  for i=1,1000 do
    local a = ffi.cast("int64_t", bit.band(i, 255))
    local b = ffi.cast("int32_t", a)
    y1 = y1 + tonumber(b)
  end
  for i=1,1000 do
    local a = ffi.cast("int64_t", bit.band(i, 255))
    local b = ffi.cast("uint32_t", a)
    y2 = y2 + tonumber(b)
  end
  for i=1,1000 do
    local a = ffi.cast("int64_t", i + 0.5)
    local b = ffi.cast("int32_t", a)
    y3 = y3 + tonumber(b)
  end
  local ref = 0
  for i=1,1000 do ref = ref + bit.band(i, 255) end
  assert(y1 == ref and y2 == ref and y3 == 500500)
  for i=1,200 do local a = i / 1.0; y = ffi.cast("int64_t", a) end
  assert(tonumber(y) == 200)
  local t8 = ffi.new("uint8_t[1]", 200)
  for i=1,200 do y = ffi.cast("int64_t", t8[0]) end
  assert(tonumber(y) == 200)
  local t16 = ffi.new("uint16_t[1]", 200)
  for i=1,200 do y = ffi.cast("int64_t", t16[0]) end
  assert(tonumber(y) == 200)
  for i=1,200 do y = ffi.cast("int64_t", i) end
  assert(tonumber(y) == 200)
end

do --- strings
  local y
  for i=1,200 do local c = string.char(65 + i % 26); y = #c end
  assert(y == 1)
  local s = "hello world"
  for i=1,200 do
    local p = i % 5 + 1
    local sub = string.sub(s, p, p + 2)
    y = string.byte(sub, 1)
  end
  assert(y == string.byte("hello world", 200 % 5 + 1))
  for i=1,200 do
    local p = i % 5 + 1
    local sub = string.sub(s, p, p + 2)
    y = string.byte(sub, p)
  end
  assert(y == string.byte(string.sub(s, 200 % 5 + 1, 200 % 5 + 3), 200 % 5 + 1))
  local s = "hello"
  for i=1,200 do y = string.sub(s, 3, 2) end
  assert(y == "")
  local s = "hello"
  local ok = true
  for i=1,200 do ok = string.sub(s, 1, i % 5 + 1) ~= "hello" end
  assert(ok == (string.sub(s, 1, 200 % 5 + 1) ~= "hello"))
  for i=1,200 do y = #string.format("%10s", "abc") end
  assert(y == 10)
  for i=1,200 do y = #string.format("%5c", 65) end
  assert(y == 5)
end

do --- profiler +jit.profile
  local profile = require("jit.profile")
  local x, y, z
  profile.start("l", function() end)
  for i=1,200 do
    x = 5
    y = 6
    z = 7
  end
  profile.stop()
  assert(x == 5 and y == 6 and z == 7)
end
