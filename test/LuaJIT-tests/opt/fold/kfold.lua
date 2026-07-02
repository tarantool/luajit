-- ===========================================================================
-- Coverage gaps in src/lj_opt_fold.c
--
-- The tests below cover the constant-folding and algebraic rules that are
-- reachable from Lua. The remaining gaps are listed here together with the
-- reason and a minimal example that does NOT reach the code in question.
--
-- Uncovered functions
-- -------------------
-- fold_kfold_ldexp (lines 197, 200-201)
--   The pattern is LDEXP KNUM KINT. On x86/x64 recff_math_ldexp() converts
--   the exponent to a number, so the IR is LDEXP KNUM KNUM and the whole
--   body is compiled out by #if LJ_TARGET_X86ORX64.
--   Example: for i=1,100 do y = math.ldexp(23, 11) end
--
-- fold_simplify_intmul_k32 (lines 1394-1399)
--   The pattern is MUL any KINT (a non-overflow-checked integer MUL).
--   On x86-64 ffi.fill() uses the 8-byte (U64/KINT64) path, so this rule is
--   only reached on i386, where ffi.fill() emits MUL INT KINT.
--   Example: local b = ffi.new("uint16_t[24]")
--            for i=1,200 do ffi.fill(b, 16, i) end
--
-- Uncovered branches (the function is entered, but the arm is not)
-- ---------------------------------------------------------------
-- kfold_int64comp: GE, UGE, UGT (lines 482, 486, 488); default (489)
--   FFI cdata comparisons are canonicalized to LT/LE/ULT/ULE, and GT is
--   emitted by swapping the operands. GE/UGE/UGT therefore never appear.
--   Example: local a = ffi.new("int64_t", 23)
--            local b = ffi.new("int64_t", 11)
--            for i=1,100 do if a >= b then y = y + 1 end end
--
-- kfold_intcomp: UGE (line 354); default (358)
--   Integer comparisons are canonicalized in the same way: a >= b becomes
--   LE b a.
--   Example: if bit.band(i, 255) >= 0 then ... end
--
-- kfold_int64comp0: UGE any KINT64 with zero (line 501)
--   Unsigned a >= 0 is normalized or folded before a KINT64 zero operand
--   reaches the rule.
--   Example: local a = ffi.new("uint64_t", 23)
--            if a >= 0 then ... end
--
-- kfold_ldexp body (lines 200-201)
--   See fold_kfold_ldexp above.
--
-- simplify_intsubsub_rightcancel body (lines 1474-1477)
--   The rule needs a non-overflow-checked integer SUB. On dual-number builds
--   integer subtraction is recorded as SUBOV; on single-number builds SUB
--   has type num and the !irt_isnum() check fails.
--   Example: local a = bit.band(i, 255); local b = bit.band(i, 127)
--            local c = a - b; y = a - c
--
-- NEXTFOLD fallbacks gated on JIT_F_OPT_FOLD / JIT_F_OPT_ABC
--   (for example lines 2199, 2219, 2229, 2237, 2246, 2262)
--   These paths are only taken when the corresponding optimization is
--   disabled. With the default flags FOLD/ABC are enabled and the load is
--   handled by FOLD or CSE instead.
--   Example: jit.opt.start("-fold") together with #t or a string length.
--
-- lj_assertJ default arms (lines 286, 358, 489)
--   These are abort-by-design fallbacks for invalid IR opcodes. They are
--   not reachable from valid Lua code.
--
-- Other partially covered rules (simplify_conv_i64_num,
-- simplify_conv_sext, simplify_conv_flt_num, kfold_strcmp, ...) are
-- reachable in principle: they are covered by the rest of the LuaJIT test
-- suite or need additional targeted tests.
-- ===========================================================================

local bit = require("bit")
local ffi = require("ffi")

-- ============================================================
-- Tests for the constant-folding patterns of src/lj_opt_fold.c.
--
-- Most fold rules only fire when their operands are NOT
-- loop-invariant constants: with constant operands the JIT
-- pre-folds the expression earlier (KNUM/KINT/KGC/...) and the
-- intended rule below is never reached. Hence the tests use
-- values derived from the loop counter (i % k, i + 0.5, ...) so
-- that the needed IR shape (NEG, BAND, SUB, SNEW, TOSTR, cdata
-- payload, etc.) survives until the fold in question is tried.
--
-- FFI patterns require the constant cdata to be created *inside*
-- the traced loop (ffi.new in the body) so the payload load
-- (FLOAD CDATA_*) can be folded to KINT/KINT64 first.
--
-- See the coverage-gap list at the top of this file.
-- ============================================================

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
-- kfold2.lua
------------------------------------------------------------------

do --- int neg
  local y = 0
  for i=1,100 do local a = 23; y = -a end; assert(y == -23)
  for i=1,100 do local a = -23; y = -a end; assert(y == 23)
  for i=1,100 do local a = 0; y = -a end; assert(y == 0)
end

do --- band bor bxor int
  local y = 0
  for i=1,100 do local a, b = 0xaa, 0x55; y = bit.band(a, b) end; assert(y == 0)
  for i=1,100 do local a, b = 0xff, 0x55; y = bit.band(a, b) end; assert(y == 0x55)
  for i=1,100 do local a, b = 0xaa, 0x55; y = bit.bor(a, b) end; assert(y == 0xff)
  for i=1,100 do local a, b = 0xaa, 0x55; y = bit.bxor(a, b) end; assert(y == 0xff)
end

do --- shifts int
  local y = 0
  for i=1,100 do local a, b = 23, 2; y = bit.lshift(a, b) end; assert(y == 92)
  for i=1,100 do local a, b = 23, 2; y = bit.rshift(a, b) end; assert(y == 5)
  for i=1,100 do local a, b = -23, 2; y = bit.arshift(a, b) end; assert(y == -6)
  for i=1,100 do local a, b = 23, 30; y = bit.rol(a, b) end; assert(y == -1073741819)
  for i=1,100 do local a, b = 23, 30; y = bit.ror(a, b) end; assert(y == 92)
end

do --- bnot bswap int
  local y = 0
  for i=1,100 do local a = 23; y = bit.bnot(a) end; assert(y == -24)
  for i=1,100 do local a = 0x12345678; y = bit.bswap(a) end; assert(y == 0x78563412)
end

do --- int comparisons
  local y = 0
  for i=1,100 do local a, b = 23, 11; if a > b then y = y + 1 end end; assert(y == 100)
  for i=1,100 do local a, b = 23, 11; if a >= b then y = y + 1 end end; assert(y == 200)
  for i=1,100 do local a, b = 11, 23; if a < b then y = y + 1 end end; assert(y == 300)
  for i=1,100 do local a, b = 11, 23; if a <= b then y = y + 1 end end; assert(y == 400)
  for i=1,100 do local a, b = 23, 11; if a ~= b then y = y + 1 end end; assert(y == 500)
  for i=1,100 do local a, b = 23, 23; if a == b then y = y + 1 end end; assert(y == 600)
end

do --- float comparisons
  local y = 0
  for i=1,100 do local a, b = 23.5, 11.5; if a > b then y = y + 1 end end; assert(y == 100)
  for i=1,100 do local a, b = 11.5, 23.5; if a < b then y = y + 1 end end; assert(y == 200)
  for i=1,100 do local a, b = 23.5, 23.5; if a == b then y = y + 1 end end; assert(y == 300)
end

do --- tostr int
  local s
  for i=1,100 do local a = 123; s = tostring(a) end; assert(s == "123")
  for i=1,100 do local a = -42; s = tostring(a) end; assert(s == "-42")
end

do --- tostr char
  local s
  for i=1,100 do local a = 65; s = string.char(a) end; assert(s == "A")
end

do --- strto
  local n
  for i=1,100 do local s = "123"; n = tonumber(s) end; assert(n == 123)
  for i=1,100 do local s = "3.14"; n = tonumber(s) end; assert(n == 3.14)
end

do --- string len
  local y = 0
  for i=1,100 do local s = "hello"; y = #s end; assert(y == 5)
  for i=1,100 do local s = ""; y = #s end; assert(y == 0)
  for i=1,100 do local s = "a"; y = #s end; assert(y == 1)
end

do --- string len from char
  local y = 0
  for i=1,100 do local s = string.char(65); y = #s end; assert(y == 1)
end

do --- abs of abs
  local y = 0
  for i=1,100 do local a = -23; y = math.abs(math.abs(a)) end; assert(y == 23)
  for i=1,100 do local a = 23; y = math.abs(math.abs(a)) end; assert(y == 23)
end

do --- abs of neg
  local y = 0
  for i=1,100 do local a = 23; y = math.abs(-a) end; assert(y == 23)
  for i=1,100 do local a = -23; y = math.abs(-a) end; assert(y == 23)
end

do --- double neg
  local y = 0
  for i=1,100 do local a = 23; y = -(-a) end; assert(y == 23)
  for i=1,100 do local a = -23; y = -(-a) end; assert(y == -23)
end

do --- double bnot
  local y = 0
  for i=1,100 do local a = 23; y = bit.bnot(bit.bnot(a)) end; assert(y == 23)
end

do --- double bswap
  local y = 0
  for i=1,100 do local a = 0x12345678; y = bit.bswap(bit.bswap(a)) end; assert(y == 0x12345678)
end

do --- fp add neg
  local y = 0
  for i=1,100 do local a, b = 23, 11; y = (-a) + b end; assert(y == -23 + 11)
  for i=1,100 do local a, b = 23, 11; y = a + (-b) end; assert(y == 23 - 11)
end

do --- fp sub
  local y = 0
  for i=1,100 do local a, b = 23, 11; y = a - (-b) end; assert(y == 34)
  for i=1,100 do local a = 23; y = a - 0 end; assert(y == 23)
end

do --- fp mul by 1
  local y = 0
  for i=1,100 do local a = 23; y = a * 1 end; assert(y == 23)
  for i=1,100 do local a = 23.5; y = a * 1 end; assert(y == 23.5)
end

do --- fp mul by -1
  local y = 0
  for i=1,100 do local a = 23; y = a * -1 end; assert(y == -23)
  for i=1,100 do local a = -23; y = a * -1 end; assert(y == 23)
end

do --- fp mul by 2
  local y = 0
  for i=1,100 do local a = 23; y = a * 2 end; assert(y == 46)
end

do --- fp div by power of 2
  local y = 0
  for i=1,100 do local a = 23; y = a / 2 end; assert(y == 23/2)
  for i=1,100 do local a = 23; y = a / 4 end; assert(y == 23/4)
  for i=1,100 do local a = 23; y = a / 8 end; assert(y == 23/8)
end

do --- pow by 0 1 2
  local y = 0
  for i=1,100 do local a = 23; y = a ^ 0 end; assert(y == 1)
  for i=1,100 do local a = 23; y = a ^ 1 end; assert(y == 23)
  for i=1,100 do local a = 23; y = a ^ 2 end; assert(y == 23 * 23)
end

do --- int add 0
  local y = 0
  for i=1,100 do local a = 23; y = a + 0 end; assert(y == 23)
end

do --- int sub 0
  local y = 0
  for i=1,100 do local a = 23; y = a - 0 end; assert(y == 23)
end

do --- 0 sub i
  local y = 0
  for i=1,100 do local a = 23; y = 0 - a end; assert(y == -23)
  for i=1,100 do local a = -23; y = 0 - a end; assert(y == 23)
end

do --- int sub self
  local y = 0
  for i=1,100 do local a = 23; y = a - a end; assert(y == 0)
  for i=1,100 do local a = -23; y = a - a end; assert(y == 0)
end

do --- int mul by 0 1 2
  local y = 0
  for i=1,100 do local a = 23; y = a * 0 end; assert(y == 0)
  for i=1,100 do local a = 23; y = a * 1 end; assert(y == 23)
end

do --- int mul by power of 2
  local y = 0
  for i=1,100 do local a = 23; y = a * 4 end; assert(y == 92)
  for i=1,100 do local a = 23; y = a * 8 end; assert(y == 184)
end

do --- int mod power of 2
  local y = 0
  for i=1,100 do local a = 23; y = a % 4 end; assert(y == 23 % 4)
  for i=1,100 do local a = 23; y = a % 8 end; assert(y == 23 % 8)
  for i=1,100 do local a = 100; y = a % 16 end; assert(y == 100 % 16)
end

do --- 0 mod i
  local y = 0
  for i=1,100 do local a = 23; y = 0 % a end; assert(y == 0)
end

do --- band with 0 and -1
  local y = 0
  for i=1,100 do local a = 23; y = bit.band(a, 0) end; assert(y == 0)
  for i=1,100 do local a = 23; y = bit.band(a, -1) end; assert(y == 23)
  for i=1,100 do local a = 23; y = bit.band(a, 0xffffffff) end; assert(y == 23)
end

do --- bor with 0 and -1
  local y = 0
  for i=1,100 do local a = 23; y = bit.bor(a, 0) end; assert(y == 23)
  for i=1,100 do local a = 23; y = bit.bor(a, -1) end; assert(y == -1)
end

do --- bxor with 0 and -1
  local y = 0
  for i=1,100 do local a = 23; y = bit.bxor(a, 0) end; assert(y == 23)
  for i=1,100 do local a = 23; y = bit.bxor(a, -1) end; assert(y == -24)
end

do --- shift by 0
  local y = 0
  for i=1,100 do local a = 23; y = bit.lshift(a, 0) end; assert(y == 23)
  for i=1,100 do local a = 23; y = bit.rshift(a, 0) end; assert(y == 23)
  for i=1,100 do local a = -23; y = bit.arshift(a, 0) end; assert(y == -23)
  for i=1,100 do local a = 23; y = bit.rol(a, 0) end; assert(y == 23)
  for i=1,100 do local a = 23; y = bit.ror(a, 0) end; assert(y == 23)
end

do --- shift of 0
  local y = 0
  for i=1,100 do local a = 2; y = bit.lshift(0, a) end; assert(y == 0)
  for i=1,100 do local a = 2; y = bit.rshift(0, a) end; assert(y == 0)
end

do --- shift of -1
  local y = 0
  for i=1,100 do local a = 2; y = bit.arshift(-1, a) end; assert(y == -1)
  for i=1,100 do local a = 2; y = bit.rol(-1, a) end; assert(y == -1)
  for i=1,100 do local a = 2; y = bit.ror(-1, a) end; assert(y == -1)
end

do --- band x x
  local y = 0
  for i=1,100 do local a = 23; y = bit.band(a, a) end; assert(y == 23)
  for i=1,100 do local a = 23; y = bit.bor(a, a) end; assert(y == 23)
end

do --- bxor x x
  local y = 0
  for i=1,100 do local a = 23; y = bit.bxor(a, a) end; assert(y == 0)
end

do --- min max x x
  local y = 0
  for i=1,100 do local a = 23; y = math.min(a, a) end; assert(y == 23)
  for i=1,100 do local a = 23; y = math.max(a, a) end; assert(y == 23)
end

do --- int sub cancel
  local y = 0
  for i=1,100 do local a, b = 23, 11; y = (a + b) - a end; assert(y == 11)
  for i=1,100 do local a, b = 23, 11; y = (a + b) - b end; assert(y == 23)
  for i=1,100 do local a, b = 23, 11; y = a - (a - b) end; assert(y == 11)
end

do --- int sub add cancel
  local y = 0
  for i=1,100 do local a, b = 23, 11; y = a - (a + b) end; assert(y == -11)
  for i=1,100 do local a, b = 23, 11; y = a - (b + a) end; assert(y == -11)
end

do --- int sub add add cancel
  local y = 0
  for i=1,100 do local a, b, c = 23, 11, 5; y = (a + b) - (a + c) end; assert(y == 11 - 5)
  for i=1,100 do local a, b, c = 23, 11, 5; y = (a + b) - (c + a) end; assert(y == 11 - 5)
  for i=1,100 do local a, b, c = 23, 11, 5; y = (b + a) - (a + c) end; assert(y == 11 - 5)
  for i=1,100 do local a, b, c = 23, 11, 5; y = (b + a) - (c + a) end; assert(y == 11 - 5)
end

do --- reassoc add
  local y = 0
  for i=1,100 do local a = 23; y = (a + 5) + 3 end; assert(y == 23 + 5 + 3)
  for i=1,100 do local a = 23; y = (a + 5) + (-5) end; assert(y == 23)
end

do --- reassoc band bor bxor
  local y = 0
  for i=1,100 do local a = 23; y = bit.band(bit.band(a, 0xf0), 0x0f) end; assert(y == 0)
  for i=1,100 do local a = 23; y = bit.bor(bit.bor(a, 0xf0), 0x0f) end; assert(y == 0xff)
  for i=1,100 do local a = 23; y = bit.bxor(bit.bxor(a, 0xf0), 0x0f) end; assert(y == bit.bxor(23, 0xff))
end

do --- reassoc band dup
  local y = 0
  for i=1,100 do local a, b = 23, 0xf0; y = bit.band(bit.band(a, b), a) end; assert(y == bit.band(23, 0xf0))
  for i=1,100 do local a, b = 23, 0xf0; y = bit.band(bit.band(a, b), b) end; assert(y == bit.band(23, 0xf0))
  for i=1,100 do local a, b = 23, 0xf0; y = bit.bor(bit.bor(a, b), a) end; assert(y == bit.bor(23, 0xf0))
  for i=1,100 do local a, b = 23, 0xf0; y = bit.bor(bit.bor(a, b), b) end; assert(y == bit.bor(23, 0xf0))
end

do --- reassoc bxor
  local y = 0
  for i=1,100 do local a, b = 23, 11; y = bit.bxor(bit.bxor(a, b), a) end; assert(y == 11)
  for i=1,100 do local a, b = 23, 11; y = bit.bxor(bit.bxor(a, b), b) end; assert(y == 23)
end

do --- reassoc shift
  local y = 0
  for i=1,100 do local a = 1; y = bit.lshift(bit.lshift(a, 1), 2) end; assert(y == 8)
  for i=1,100 do local a = 64; y = bit.rshift(bit.rshift(a, 2), 1) end; assert(y == 8)
end

do --- reassoc min max
  local y = 0
  for i=1,100 do local a, b = 11, 23; y = math.max(math.max(a, 10), b) end; assert(y == 23)
  for i=1,100 do local a, b = 11, 23; y = math.min(math.min(a, 10), b) end; assert(y == 10)
end

do --- eq ne nil
  local y = 0
  for i=1,100 do local a = nil; if a == nil then y = y + 1 end end; assert(y == 100)
  for i=1,100 do local a = nil; if not (a ~= nil) then y = y + 1 end end; assert(y == 200)
  for i=1,100 do local a = 23; if a ~= nil then y = y + 1 end end; assert(y == 300)
end

do --- eq same string
  local y = 0
  for i=1,100 do local a = "hello"; if a == a then y = y + 1 end end; assert(y == 100)
end

do --- eq snew kgc
  local y = 0
  local s = "hello"
  for i=1,100 do local r = string.sub(s, 1, 3) == "hel"; if r then y = y + 1 end end; assert(y == 100)
  for i=1,100 do local r = string.sub(s, 1, 3) ~= "hel"; if r then y = y + 1 end end; assert(y == 100)
end

do --- floor ceil round of int
  local y = 0
  for i=1,100 do local a = 23; y = math.floor(math.floor(a)) end; assert(y == 23)
  for i=1,100 do local a = 23; y = math.ceil(math.ceil(a)) end; assert(y == 23)
end

do --- tobit
  local y = 0
  for i=1,100 do local a = 23.0; y = bit.tobit(a) end; assert(y == 23)
  for i=1,100 do local a = -23.0; y = bit.tobit(a) end; assert(y == -23)
end

do --- conv int num
  local y = 0
  for i=1,100 do local a = 23; y = a + 0.5 end; assert(y == 23.5)
end

do --- kfold_xload
  local y = 0
  local s = "abc"
  for i=1,100 do local b = string.byte(s, 2) end; assert(string.byte(s, 2) == 98)
end

do --- string sub fold
  local y
  for i=1,100 do local a, b = "hello", 3; y = string.sub(a, 1, b) end; assert(y == "hel")
end

do --- guard conv fails
  local x, k, t = 0, 1.5, {1, [1.5] = 2}
  for i=1,200 do x = x + t[k]; k = k == 1 and 1.5 or 1 end
  assert(x == 300)
end

do --- fp sub zero
  local y = 0
  for i=1,100 do local a = i; y = (a + 0.5) - 0 end; assert(y == 100.5)
end

do --- fp neg sub
  local y = 0
  for i=1,100 do local a = i; y = (-a) - 5 end; assert(y == -105)
end

do --- fp neg mul
  local y = 0
  for i=1,100 do local a = i; y = (-a) * 2 end; assert(y == -200)
  for i=1,100 do local a = i; y = (-a) * (-1) end; assert(y == 100)
end

do --- fp neg div
  local y = 0
  for i=1,100 do local a = i; y = (-a) / 2 end; assert(y == -50)
end

do --- fp neg neg mul div
  local y = 0
  for i=1,100 do local a, b = i, i+1; y = (-a) * (-b) end; assert(y == 10100)
  for i=1,100 do local a, b = i, i+1; y = (-a) / (-b) end; assert(y == 100/101)
end

do --- floor ceil round shortcut
  local y = 0
  for i=1,100 do local a = i; y = math.floor(math.ceil(a)) end; assert(y == 100)
  for i=1,100 do local a = i + 0.5; y = math.ceil(math.floor(a)) end; assert(y == 100)
end

do --- lshift by 1 to add
  local y = 0
  for i=1,100 do local a = 23; y = bit.lshift(a, 1) end; assert(y == 46)
  for i=1,100 do local a = 23; y = bit.lshift(a, 0) end; assert(y == 23)
end

do --- shift andk
  local y = 0
  for i=1,100 do local a, b = 23, 0; y = bit.lshift(a, bit.band(b, 31)) end; assert(y == 23)
  for i=1,100 do local a, b = 23, 31; y = bit.rshift(a, bit.band(b, 31)) end; assert(y == 0)
end

do --- shiftk andk
  local y = 0
  for i=1,100 do local a = i; y = bit.lshift(bit.band(a, 0x0f), 2) end; assert(y == 16)
end

do --- andk shiftk
  local y = 0
  for i=1,100 do local a = i; y = bit.band(bit.rshift(a, 4), 0x0fffffff) end; assert(y == 6)
end

do --- andor k
  local y = 0
  for i=1,100 do local a = i; y = bit.band(bit.bor(a, 0xf0), 0x0f) end; assert(y == 4)
  for i=1,100 do local a = i; y = bit.bor(bit.band(a, -256), 0xff) end; assert(y == 255)
end

do --- reassoc minmax dup
  local y = 0
  for i=1,100 do local a, b = 11, 23; y = math.max(math.max(a, b), b) end; assert(y == 23)
  for i=1,100 do local a, b = 11, 23; y = math.min(math.min(a, b), b) end; assert(y == 11)
end

do --- table fwd href tnew
  local t
  for i=1,100 do t = {}; t[i] = i end; assert(t[100] == 100)
end

do --- fwd sload
  local function f(x)
    for i=1,100 do x = x + 1 end
    return x
  end
  assert(f(10) == 110)
end

do --- barrier tnew
  local t
  for i=1,100 do t = {}; t[i] = i end
  assert(t[100] == 100)
end

do --- prof
  local y = 0
  for i=1,100 do y = y + 1 end
  assert(y == 100)
end

do --- abc elim
  local t = {}
  for i=1,100 do t[i] = i end
  local s = 0
  for i=1,100 do s = s + t[i] end
  assert(s == 5050)
end

do --- cse conv
  local y = 0
  for i=1,100 do local a = i; y = tonumber(tostring(a)) end; assert(y == tonumber(tostring(100)))
end

do --- tostr knum
  local s
  for i=1,100 do local a = 23.5; s = tostring(a) end; assert(s == "23.5")
end

do --- strto foldable
  local n
  for i=1,100 do local s = "1e2"; n = tonumber(s) end; assert(n == 100)
end

do --- tostr then strto cycle
  local n
  for i=1,100 do local a = 123; n = tonumber(tostring(a)) end; assert(n == 123)
end

do --- string eq same
  local y = 0
  for i=1,100 do local a = "test"; if a == a then y = y + 1 end end; assert(y == 100)
end

do --- int sub k to add
  local y = 0
  for i=1,100 do local a = 23; y = a - 5 end; assert(y == 18)
end

------------------------------------------------------------------
-- kfold3.lua
------------------------------------------------------------------

do --- i64 add sub mul +ffi
  local y
  for i=1,100 do local a = ffi.new("int64_t", 23); local b = ffi.new("int64_t", 11); y = tonumber(a + b) end; assert(y == 34)
  for i=1,100 do local a = ffi.new("int64_t", 23); local b = ffi.new("int64_t", 11); y = tonumber(a - b) end; assert(y == 12)
  for i=1,100 do local a = ffi.new("int64_t", 23); local b = ffi.new("int64_t", 11); y = tonumber(a * b) end; assert(y == 253)
end

do --- i64 band bor bxor +ffi
  local y
  for i=1,100 do local a = ffi.new("int64_t", 0xaa); local b = ffi.new("int64_t", 0x55); y = tonumber(bit.band(a, b)) end; assert(y == 0)
  for i=1,100 do local a = ffi.new("int64_t", 0xaa); local b = ffi.new("int64_t", 0x55); y = tonumber(bit.bor(a, b)) end; assert(y == 0xff)
  for i=1,100 do local a = ffi.new("int64_t", 0xaa); local b = ffi.new("int64_t", 0x55); y = tonumber(bit.bxor(a, b)) end; assert(y == 0xff)
end

do --- i64 shifts +ffi
  local y
  for i=1,100 do local a = ffi.new("int64_t", 23); y = tonumber(bit.lshift(a, 2)) end; assert(y == 92)
  for i=1,100 do local a = ffi.new("int64_t", 23); y = tonumber(bit.rshift(a, 2)) end; assert(y == 5)
end

do --- i64 bnot bswap +ffi
  local y
  for i=1,100 do local a = ffi.new("int64_t", 23); y = tonumber(bit.bnot(a)) end; assert(y == -24)
end

do --- i64 comparisons +ffi
  local y = 0
  for i=1,100 do local a = ffi.new("int64_t", 23); local b = ffi.new("int64_t", 11); if a > b then y = y + 1 end end; assert(y == 100)
  for i=1,100 do local a = ffi.new("int64_t", 23); local b = ffi.new("int64_t", 23); if a == b then y = y + 1 end end; assert(y == 200)
end

do --- i64 conv num +ffi
  local y
  for i=1,100 do local a = ffi.new("int64_t", 23); y = tonumber(a) end; assert(y == 23)
end

do --- i64 add 0 +ffi
  local y
  for i=1,100 do local a = ffi.new("int64_t", 23); local z = ffi.new("int64_t", 0); y = tonumber(a + z) end; assert(y == 23)
end

do --- i64 sub 0 +ffi
  local y
  for i=1,100 do local a = ffi.new("int64_t", 23); local z = ffi.new("int64_t", 0); y = tonumber(a - z) end; assert(y == 23)
end

do --- u64 comparisons +ffi
  local y = 0
  for i=1,100 do
    local a = ffi.new("uint64_t", 23)
    local b = ffi.new("uint64_t", 11)
    if a > b then y = y + 1 end
  end; assert(y == 100)
end

do --- u64 comp0 +ffi
  local y = 0
  for i=1,100 do
    local a = ffi.new("uint64_t", 23)
    if a >= 0 then y = y + 1 end
  end; assert(y == 100)
end

do --- i64 reassoc add +ffi
  local y
  for i=1,100 do local a = ffi.new("int64_t", 23); local k1 = ffi.new("int64_t", 5); local k2 = ffi.new("int64_t", 3); y = tonumber((a + k1) + k2) end; assert(y == 31)
end

do --- i64 mul by const +ffi
  local y
  for i=1,100 do local a = ffi.new("int64_t", 23); local m = ffi.new("int64_t", 4); y = tonumber(a * m) end; assert(y == 92)
  for i=1,100 do local a = ffi.new("int64_t", 23); local m = ffi.new("int64_t", 1); y = tonumber(a * m) end; assert(y == 23)
  for i=1,100 do local a = ffi.new("int64_t", 23); local m = ffi.new("int64_t", 0); y = tonumber(a * m) end; assert(y == 0)
end

do --- i64 cdata field +ffi
  local y
  for i=1,100 do
    local a = ffi.new("int64_t", 42)
    y = tonumber(a)
  end; assert(y == 42)
end

do --- i64 pointer cdata +ffi
  local buf = ffi.new("int8_t[8]")
  ffi.fill(buf, 8, 0)
  local y
  for i=1,100 do
    local p = ffi.cast("int64_t *", buf)
    p[0] = 42
    y = tonumber(p[0])
  end; assert(y == 42)
end

------------------------------------------------------------------
-- kfold4.lua
------------------------------------------------------------------

-- 1. shortcut_leftleft: NEG NEG any -> any, BNOT BNOT any -> any, BSWAP BSWAP any -> any
do --- neg neg bnot bswap
  local y
  for i=1,200 do local a = i + 0.5; y = -(-a) end; assert(math.abs(y - 200.5) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = bit.bnot(bit.bnot(i)) end; assert(y == 200)
  for i=1,200 do local a = 0x12345678; y = bit.bswap(bit.bswap(a)) end; assert(y == 0x12345678)
end

-- 2. simplify_numadd_negx: ADD NEG any -> SUB any NEG.op1  ((-a) + b -> b - a)
do --- neg a + b float
  local y
  for i=1,200 do local a, b = i + 0.5, 2.5; y = (-a) + b end; assert(math.abs(y - (-200.5 + 2.5)) < 1e-10)
end

-- 3. simplify_numadd_xneg: ADD any NEG -> SUB any NEG.op1  (a + (-b) -> a - b)
do --- a + neg b float
  local y
  for i=1,200 do local a, b = i + 0.5, 2.5; y = a + (-b) end; assert(math.abs(y - (200.5 - 2.5)) < 1e-10)
end

-- 4. simplify_numsub_negk: SUB NEG KNUM -> SUB (-KNUM) NEG.op1  ((-x) - k -> (-k) - x)
do --- neg x - k float
  local y
  for i=1,200 do local a = i + 0.5; y = (-a) - 5.0 end; assert(math.abs(y - (-200.5 - 5.0)) < 1e-10)
end

-- 5. simplify_numsub_xneg: SUB any NEG -> ADD any NEG.op1  (a - (-b) -> a + b)
do --- a - neg b float
  local y
  for i=1,200 do local a, b = i + 0.5, 2.5; y = a - (-b) end; assert(math.abs(y - (200.5 + 2.5)) < 1e-10)
end

-- 6. simplify_nummuldiv_negk: MUL/DIV NEG KNUM -> MUL/DIV (-KNUM) NEG.op1  ((-a) * k -> a * (-k))
do --- neg a mul k float
  local y
  for i=1,200 do local a = i + 0.5; y = (-a) * 2.0 end; assert(math.abs(y - (-200.5 * 2.0)) < 1e-10)
end

-- 7. simplify_nummuldiv_negneg: MUL/DIV NEG NEG -> MUL/DIV op1.op1 op2.op1  ((-a) * (-b) -> a * b)
do --- neg a mul neg b float
  local y
  for i=1,200 do local a, b = i + 0.5, (i+1) + 0.5; y = (-a) * (-b) end
  assert(math.abs(y - (200.5 * 201.5)) < 1e-10)
  for i=1,200 do local a, b = i + 0.5, (i+1) + 0.5; y = (-a) / (-b) end
  assert(math.abs(y - (200.5 / 201.5)) < 1e-10)
end

-- 8. simplify_numpow_k: POW any KNUM ->   x^0 = 1, x^1 = x, x^2 = x*x
do --- pow k float const
  local y
  for i=1,200 do local a = i + 0.5; y = a ^ 0 end; assert(y == 1.0)
  for i=1,200 do local a = i + 0.5; y = a ^ 1 end; assert(math.abs(y - 200.5) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = a ^ 2 end; assert(math.abs(y - (200.5 * 200.5)) < 1e-10)
end

-- 9. kfold_intop: IR_SUB, IR_MUL, IR_NEG in reassoc_intarith_k/kfold_intarith
-- These fire when SUB/SUB KINT, MUL/MUL KINT, NEG KINT patterns are folded
do --- reassoc sub k int
  local y
  for i=1,200 do local a = bit.band(i, 255); y = (a - 10) - 3 end; assert(y == 187)
end
do --- reassoc mul k int
  local y
  for i=1,200 do local a = bit.band(i, 255); y = (a * 5) * 3 end; assert(y == 3000)
end
do --- neg k int
  local y
  for i=1,200 do local a = bit.band(i, 255); y = -a end; assert(y == -200)
end

-- 10. kfold_intcomp: unsigned comparisons ULT, UGE (KINT KINT)
do --- uint comp via bit
  local y = 0
  for i=1,200 do if bit.band(i, 0xffffffff) >= 0 then y = y + 1 end end; assert(y == 200)
end

-- 11. kfold_int64arith2: DIV/MOD/POW KINT64 KINT64
do --- i64 div mod pow const +ffi
  local a64 = ffi.new("int64_t", 23)
  local b64 = ffi.new("int64_t", 11)
  local y
  for i=1,200 do y = tonumber(a64 / b64) end; assert(y == 2)
  for i=1,200 do y = tonumber(a64 % b64) end; assert(y == 1)
end

-- 12. kfold_bswap64: BSWAP KINT64
do --- i64 bswap const +ffi
  local a64 = ffi.new("int64_t", 0x0102030405060708)
  local y
  for i=1,200 do y = tonumber(bit.bswap(a64)) end
end

-- 13. kfold_int64comp: GE, LE, GT, UGE, UGT KINT64 KINT64
do --- i64 comp all const +ffi
  local a64 = ffi.new("int64_t", 23)
  local b64 = ffi.new("int64_t", 11)
  local y = 0
  for i=1,200 do if a64 >= b64 then y = y + 1 end end; assert(y >= 200)
  for i=1,200 do if b64 <= a64 then y = y + 1 end end
  for i=1,200 do if a64 > b64 then y = y + 1 end end
  local ua = ffi.new("uint64_t", 23)
  local ub = ffi.new("uint64_t", 11)
  for i=1,200 do if ua >= ub then y = y + 1 end end
  for i=1,200 do if ua > ub then y = y + 1 end end
end

-- 14. kfold_int64comp0: UGE any KINT64 (with constant 0)
do --- u64 always ge 0 const +ffi
  local ua = ffi.new("uint64_t", 1)
  local z64 = ffi.new("uint64_t", 0)
  local y = 0
  for i=1,200 do if ua >= z64 then y = y + 1 end end; assert(y == 200)
end

-- 15. kfold_snew_empty: SNEW any KINT with len == 0
do --- snew empty
  local y
  for i=1,200 do y = string.sub("hello", 1, 0) end; assert(y == "")
end

-- 16. kfold_strref_snew: STRREF SNEW any offset 0 -> ptr (uses string byte)
do --- strref snew offset 0
  local y
  for i=1,200 do local s = string.sub("hello", 1, 2); y = string.byte(s, 1) end; assert(y == 104)
end

-- 17. kfold_strcmp: CALLN CARG IRCALL_lj_str_cmp (string comparison)
do --- str cmp fold
  local y
  for i=1,200 do local a, b = "abc", "def"; y = a < b end; assert(y == true)
  for i=1,200 do local a, b = "def", "abc"; y = a > b end; assert(y == true)
end

-- 18. bufstr_kfold_cse: BUFSTR with empty buffer (table.concat on empty seq)
do --- bufstr empty
  local s
  for i=1,200 do s = table.concat({}, "") end; assert(s == "")
end

-- 19. bufput_kfold_fmt: putfstr, putfchar via string.format
do --- fmt putfstr char +ffi
  local s
  for i=1,200 do s = string.format("%s", "hello") end; assert(s == "hello")
  for i=1,200 do s = string.format("%c", 65) end; assert(s == "A")
end

-- 20. kfold_conv_kintu32_num: CONV KINT IRCONV_NUM_U32
do --- conv u32 to num +ffi
  local a = ffi.new("uint32_t", 0x80000000)
  local y
  for i=1,200 do y = tonumber(a) + 0.5 end; assert(math.abs(y - (tonumber(0x80000000) + 0.5)) < 1e-5)
end

-- 21. kfold_conv_kint_ext: CONV KINT IRCONV_INT_I16, INT_U16
do --- conv i16 u16 +ffi
  local a = ffi.new("int16_t", -1)
  local b = ffi.new("uint16_t", 0xFFFF)
  local y, z
  for i=1,200 do y = tonumber(a) end; assert(y == -1)
  for i=1,200 do z = tonumber(b) end; assert(z == 0xFFFF)
end

-- 22. kfold_conv_kint64_num_u64: CONV KINT64 IRCONV_NUM_U64
do --- conv u64 to num +ffi
  local a = ffi.new("uint64_t", 0xFFFFFFFF)
  local y
  for i=1,200 do y = tonumber(a) end; assert(math.abs(y - 4294967295.0) < 1e-5)
end

-- 23. kfold_conv_kint64_int_i64: CONV KINT64 IRCONV_INT_I64, IRCONV_U32_I64
do --- conv i64 to int32 +ffi
  local a = ffi.new("int64_t", 0x123456789ABC)
  local y
  for i=1,200 do y = tonumber(ffi.cast("int32_t", a)) end
end

-- 24. kfold_conv_knum_u64_num: CONV KNUM IRCONV_U64_NUM
do --- conv num to u64 +ffi
  local y
  for i=1,200 do local a = 3.14; y = tonumber(ffi.cast("uint64_t", a)) end; assert(y == 3)
end

-- 25. shortcut_left: ABS ABS FLOAD -> ABS FLOAD
do --- abs abs flo
  local t = {[1] = -23.5}
  local y
  for i=1,200 do y = math.abs(math.abs(t[1])) end; assert(math.abs(y - 23.5) < 1e-10)
end

-- 26. shortcut_dropleft: ABS NEG FLOAD -> ABS FLOAD.op1
do --- abs neg flo
  local t = {[1] = 23.5}
  local y
  for i=1,200 do y = math.abs(-tonumber(t[1])) end; assert(math.abs(y - 23.5) < 1e-10)
end

-- 27. simplify_conv_i64_num: CONV CONV IRCONV_I64_NUM (non-X64 only -> NEXTFOLD on X64)
do --- conv i64 num long +ffi
  local y
  for i=1,200 do local a = ffi.new("int32_t", i); y = tonumber(ffi.new("int64_t", a)) end; assert(y == 200)
end

-- 28. simplify_conv_int_i64: CONV CONV IRCONV_INT_I64 / U32_I64
do --- conv int i64 chain +ffi
  local y
  for i=1,200 do local a = i; y = tonumber(ffi.cast("int32_t", ffi.cast("int64_t", a))) end; assert(y == 200)
end

-- 29. simplify_floor_conv: FPMATH CONV IRFPM_FLOOR / CEIL / TRUNC
do --- floor ceil trunc of int
  local y
  for i=1,200 do y = math.floor(i) end; assert(y == 200)
  for i=1,200 do y = math.ceil(i) end; assert(y == 200)
  for i=1,200 do local a = i; y = math.floor(-a) end; assert(y == -200)
end

-- 30. simplify_conv_sext: CONV any IRCONV_I64_INT (XLOAD/ADD paths)
do --- conv sext elim +ffi
  local y
  for i=1,200 do local x = i; y = tonumber(ffi.cast("int64_t", x + 1)) end; assert(y == 201)
end

-- 31. simplify_intmul_k: RIGHTFOLD (i*0->0), LEFTFOLD (i*1->i), ADDOV (i*2->i+i)
do --- int mul 0 1 2
  local y
  for i=1,200 do y = i * 0 end; assert(y == 0)
  for i=1,200 do y = i * 1 end; assert(y == 200)
  for i=1,200 do y = i * 2 end; assert(y == 400)
end

-- 32. simplify_intmul_k32: MUL any KINT (non-overflow pow2 -> shift)
do --- int mul by pow2
  local y
  for i=1,200 do y = i * 4 end; assert(y == 800)
  for i=1,200 do y = i * 8 end; assert(y == 1600)
end

-- 33. simplify_intmod_kleft: MOD KINT any -> `0 % i -> 0`
do --- 0 mod i
  local y
  for i=1,200 do local a = 23; y = 0 % a end; assert(y == 0)
end

-- 34. simplify_intsubadd_leftcancel: (i + j) - i -> j
do --- sub add cancel int
  local y
  for i=1,200 do local a, b = 23, 11; y = (a + b) - a end; assert(y == 11)
  for i=1,200 do local a, b = 23, 11; y = (a + b) - b end; assert(y == 23)
end

-- 35. simplify_intsubsub_leftcancel: (i - j) - i -> 0 - j
do --- sub sub left cancel int
  local y
  for i=1,200 do local a, b = 23, 11; y = (a - b) - a end; assert(y == -11)
end

-- 36. simplify_intsubsub_rightcancel: i - (i - j) -> j
do --- sub sub right cancel int
  local y
  for i=1,200 do local a, b = 23, 11; y = a - (a - b) end; assert(y == 11)
end

-- 37. simplify_intsubadd_rightcancel: i - (i + j) -> 0 - j
do --- sub add right cancel int
  local y
  for i=1,200 do local a, b = 23, 11; y = a - (a + b) end; assert(y == -11)
  for i=1,200 do local a, b = 23, 11; y = a - (b + a) end; assert(y == -11)
end

-- 38. simplify_intsubaddadd_cancel: (i+j1) - (i+j2) -> j1-j2
do --- sub add add cancel int
  local y
  for i=1,200 do local a, b, c = 23, 11, 5; y = (a + b) - (a + c) end; assert(y == 6)
  for i=1,200 do local a, b, c = 23, 11, 5; y = (a + b) - (c + a) end; assert(y == 6)
  for i=1,200 do local a, b, c = 23, 11, 5; y = (b + a) - (a + c) end; assert(y == 6)
  for i=1,200 do local a, b, c = 23, 11, 5; y = (b + a) - (c + a) end; assert(y == 6)
end

-- 39. simplify_band_k: i & 0 -> 0, i & -1 -> i (need variable left, not KINT)
do --- band 0 minus1 var
  local y
  for i=1,200 do local a = bit.band(i, 255); y = bit.band(a, 0) end; assert(y == 0)
  for i=1,200 do local a = bit.band(i, 255); y = bit.band(a, -1) end; assert(y == bit.band(200, 255))
end

-- 40. simplify_bor_k: i | 0 -> i, i | -1 -> -1 (need variable left)
do --- bor 0 minus1 var
  local y
  for i=1,200 do local a = bit.band(i, 255); y = bit.bor(a, 0) end; assert(y == bit.band(200, 255))
  for i=1,200 do local a = bit.band(i, 255); y = bit.bor(a, -1) end; assert(y == -1)
end

-- 41. simplify_bxor_k: i xor -1 -> NOT i, i xor 0 -> i (need variable left)
do --- bxor minus1 0 var
  local y
  for i=1,200 do local a = bit.band(i, 255); y = bit.bxor(a, -1) end; assert(y == bit.bxor(bit.band(200, 255), -1))
  for i=1,200 do local a = bit.band(i, 255); y = bit.bxor(a, 0) end; assert(y == bit.band(200, 255))
end

-- 42. simplify_shift_ik: normalize shift mask (need variable left)
do --- shift norm mask var
  local y
  for i=1,200 do local a = i; y = bit.lshift(a, 33) end; assert(y == bit.lshift(200, 33))
  for i=1,200 do local a = i; y = bit.rshift(a, 35) end; assert(y == bit.rshift(200, 35))
  for i=1,200 do local a = bit.bxor(i, -1); y = bit.arshift(a, 35) end; assert(y == bit.arshift(bit.bxor(200, -1), 35))
end

-- 43. simplify_shift_andk: shift by (j & mask) elim mask (need variable left)
do --- shift andk elim var
  local y
  for i=1,200 do local a = i; local b = 3; y = bit.lshift(a, bit.band(b, 31)) end; assert(y == bit.lshift(200, 3))
  for i=1,200 do local a = bit.bxor(i, -1); local b = 3; y = bit.arshift(a, bit.band(b, 31)) end; assert(y == bit.arshift(bit.bxor(200, -1), 3))
end

-- 44. simplify_shift1_ki: 0 << i -> 0, 0 >> i -> 0 (need KINT left, any right)
do --- shift zero
  local y
  for i=1,200 do local a = i; y = bit.lshift(0, a) end; assert(y == 0)
  for i=1,200 do local a = i; y = bit.rshift(0, a) end; assert(y == 0)
end

-- 45. simplify_shift2_ki: -1 >> ar -> -1, -1 rol -> -1, -1 ror -> -1 (need KINT left, any right)
do --- shift minus1
  local y
  for i=1,200 do local a = i; y = bit.arshift(-1, a) end; assert(y == -1)
  for i=1,200 do local a = i; y = bit.rol(-1, a) end; assert(y == -1)
  for i=1,200 do local a = i; y = bit.ror(-1, a) end; assert(y == -1)
end

-- 46. simplify_andor_k64: BAND BOR KINT64 / BOR BAND KINT64
do --- andor 64 +ffi
  local a = ffi.new("uint64_t", 23)
  local k1 = ffi.new("uint64_t", 0xf0)
  local k2 = ffi.new("uint64_t", 0x0f)
  local y
  for i=1,200 do y = tonumber(bit.band(bit.bor(a, k1), k2)) end; assert(y == 7)
end

-- 47. reassoc_dup: BAND BAND any -> reassoc to eliminate dup
do --- reassoc band dup
  local y
  for i=1,200 do local a, b = 23, 0xf0; y = bit.band(bit.band(a, b), a) end; assert(y == bit.band(23, 0xf0))
  for i=1,200 do local a, b = 23, 0xf0; y = bit.band(bit.band(a, b), b) end; assert(y == bit.band(23, 0xf0))
end

-- 48. reassoc_bxor: (a xor b) xor a -> b
do --- reassoc bxor
  local y
  for i=1,200 do local a, b = 23, 11; y = bit.bxor(bit.bxor(a, b), a) end; assert(y == 11)
  for i=1,200 do local a, b = 23, 11; y = bit.bxor(bit.bxor(a, b), b) end; assert(y == 23)
end

-- 49. reassoc_shift overflow: combined shift > mask
do --- reassoc shift overflow
  local y
  for i=1,200 do local a = 1; y = bit.lshift(bit.lshift(a, 20), 20) end; assert(y == 0)
  for i=1,200 do local a = 1; y = bit.rshift(bit.rshift(a, 20), 20) end; assert(y == 0)
end

-- 50. reassoc_minmax_k: (x o k1) o k2 -> x o (k1 o k2) for MIN/MAX
do --- reassoc minmax k
  local y
  for i=1,200 do local a = 11; y = math.max(math.max(a, 10), 20) end; assert(y == 20)
  for i=1,200 do local a = 22; y = math.min(math.min(a, 10), 20) end; assert(y == 10)
end

-- 51. comm_comp: x >= x -> true, x <= x -> true, x < x -> false, x > x -> false
do --- comp self
  local y = 0
  for i=1,200 do local a = 23; if a >= a then y = y + 1 end end; assert(y == 200)
  for i=1,200 do local a = 23; if a <= a then y = y + 1 end end
  for i=1,200 do local a = 23; if a < a then y = y + 1 end end
  for i=1,200 do local a = 23; if a > a then y = y + 1 end end
end

-- 52. comm_dup_minmax: min(x,x) -> x, max(x,x) -> x
do --- min max dup
  local y
  for i=1,200 do local a = 23; y = math.min(a, a) end; assert(y == 23)
  for i=1,200 do local a = 23; y = math.max(a, a) end; assert(y == 23)
end

-- 53. comm_bxor: x xor x -> 0
do --- xor self
  local y
  for i=1,200 do local a = 23; y = bit.bxor(a, a) end; assert(y == 0)
end

-- 54. fload_str_len_snew: FLOAD SNEW IRFL_STR_LEN
do --- fload snew len
  local y
  for i=1,200 do local s = string.sub("hello", 1, 2); y = #s end; assert(y == 2)
end

-- 55. fload_str_len_tostr: FLOAD TOSTR IRFL_STR_LEN
do --- fload tostr char len
  local y
  for i=1,200 do local s = string.char(65); y = #s end; assert(y == 1)
end

-- 56. barrier_tnew_tdup: TBAR TNEW / TBAR TDUP (no barrier needed for new table)
do --- barrier tnew
  local t
  for i=1,200 do t = {}; t[i] = i end; assert(t[200] == 200)
end

-- 57. prof: IR_PROF dropping
do --- prof drop
  local y = 0
  for i=1,200 do y = y + 1 end; assert(y == 200)
end

-- 58. cse_carg: CARG CSE
do --- carg cse
  local function f(a, b) return a end
  local y
  for i=1,200 do y = f(i, i+1) end; assert(y == 200)
end

-- 59. simplify_numsub_k: SUB any KNUM -> x - 0.0 for float
do --- fp sub zero
  local y
  for i=1,200 do local a = i + 0.5; y = a - 0.0 end; assert(math.abs(y - 200.5) < 1e-10)
end

-- 60. simplify_nummuldiv_k: MUL any KNUM -> x * 1.0 -> x (LEFTFOLD)
do --- fp mul div 1
  local y
  for i=1,200 do local a = i + 0.5; y = a * 1.0 end; assert(math.abs(y - 200.5) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = a / 1.0 end; assert(math.abs(y - 200.5) < 1e-10)
end

-- 61. simplify_andk_shiftk: (i o k1) & k2 -> i if (-1 o k1) == k2
do --- andk shiftk
  local y
  for i=1,200 do local a = i; y = bit.band(bit.rshift(a, 4), 0x0fffffff) end; assert(y == 12)
end

-- 62. simplify_shiftk_andk: (i & k1) o k2 -> (i o k2) & (k1 o k2)
do --- shiftk andk
  local y
  for i=1,200 do local a = i; y = bit.lshift(bit.band(a, 0x0f), 2) end; assert(y == bit.lshift(bit.band(200, 0x0f), 2))
end

-- 63. simplify_intsub_k: SUB any KINT -> i - k -> i + (-k)
do --- sub k to add
  local y
  for i=1,200 do local a = 23; y = a - 5 end; assert(y == 18)
end

-- 64. kfold_intcomp0: UGE any KINT (with 0)
do --- uge zero drop
  local y = 0
  for i=1,200 do local a = 23; if a >= 0 then y = y + 1 end end; assert(y == 200)
end

-- 65. simplify_intsub_k64: SUB any KINT64 -> i - 0 -> i
do --- i64 sub 0 const +ffi
  local a64 = ffi.new("int64_t", 23)
  local z64 = ffi.new("int64_t", 0)
  local y
  for i=1,200 do y = tonumber(a64 - z64) end; assert(y == 23)
end

-- 66. simplify_bor_k64: BOR any KINT64 -> simplify
do --- bor 0 64 const +ffi
  local a = ffi.new("int64_t", 23)
  local z = ffi.new("int64_t", 0)
  local y
  for i=1,200 do y = tonumber(bit.bor(a, z)) end; assert(y == 23)
end

-- 67. simplify_band_k64: BAND any KINT64 -> simplify
do --- band minus1 64 const +ffi
  local a = ffi.new("int64_t", 23)
  local m1 = ffi.new("int64_t", -1)
  local y
  for i=1,200 do y = tonumber(bit.band(a, m1)) end; assert(y == 23)
end

-- 68. kfold_strref_snew with reassociate: strref(snew(strref(str, a), len), b) -> strref(str, a+b)
do --- strref reassoc chain
  local y
  for i=1,200 do local s = "hello"; local r = string.sub(s, 1, 3); y = string.byte(r, 2) end; assert(y == 101)
end

-- 69. kfold_snew_empty via string.rep with count 0
do --- snew empty rep
  local y
  for i=1,200 do y = string.rep("x", 0) end; assert(y == "")
end

-- 70. kfold_tostr_knum (TOSTR KNUM) - string.format
do --- tostr knum
  local y
  for i=1,200 do local a = 23.5; y = tostring(a) end
end

-- 71. kfold_int64shift (BSAR for 64-bit with constant)
do --- i64 bsar const +ffi
  local a = ffi.new("int64_t", -23)
  local y
  for i=1,200 do y = tonumber(bit.arshift(a, 2)) end; assert(y == -6)
end

-- 72. kfold_int64shift (BSHR/BROL/BROR for 64-bit with const)
do --- i64 shift all const +ffi
  local a = ffi.new("uint64_t", 0x8000000000000000)
  local y
  for i=1,200 do y = tonumber(bit.rshift(a, 2)) end
  for i=1,200 do local b = ffi.new("uint64_t", 1); y = tonumber(bit.rol(b, 2)) end
  for i=1,200 do local b = ffi.new("uint64_t", 1); y = tonumber(bit.ror(b, 2)) end
end

-- 73. simplify_shift_ik: bror -> brol conversion (non-UNIFYROT)
do --- bror to brol
  local y
  for i=1,200 do local a = 23; y = bit.ror(a, 2) end; assert(y == -1073741819)
end

-- 74. reassoc_minmax_k: combined min then max or max then min
do --- min max chain
  local y
  for i=1,200 do local a = 11; y = math.max(math.min(a, 10), 20) end; assert(y == 20)
  for i=1,200 do local a = 22; y = math.min(math.max(a, 10), 20) end; assert(y == 20)
end

-- 75. simplify_intsub: i - i -> 0
do --- sub self
  local y
  for i=1,200 do local a = i; y = a - a end; assert(y == 0)
end

------------------------------------------------------------------
-- kfold5.lua
------------------------------------------------------------------

-- 1. kfold_ldexp: FPMATH KNUM IRFPM_LDEXP (x86-64: enters but returns NEXTFOLD)
do --- ldexp x86-64
  local y
  for i=1,200 do y = math.ldexp(1.5, i) end
  assert(math.abs(y - math.ldexp(1.5, 200)) < 1e-10)
end

-- 2. kfold_int64comp: LT/ULT/ULE KINT64 KINT64 (signed+unsigned)
do --- int64 lt ult ule
  local y = 0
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
end

-- 3. simplify_intsubadd_rightcancel: SUB any ADD   i - (i + j) => 0 - j
do --- int subadd rightcancel
  local y
  for i=1,200 do local a, b = i, i+1; y = a - (a + b) end
  assert(y == -201)
end

-- 4. shortcut_round: FPMATH FPMATH IRFPM_FLOOR/CEIL/TRUNC  floor(floor(x)) => floor(x)
do --- floor floor shortcut
  local y
  for i=1,200 do y = math.floor(math.floor(i + 0.5)) end
  assert(y == 200)
  for i=1,200 do y = math.ceil(math.ceil(i - 0.5)) end
  assert(y == 200)
end

-- 5. kfold_int64arith: ADD/SUB/MUL/BAND/BOR/BXOR KINT64 KINT64
do --- int64 arith kk
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", 23)
    local b = ffi.new("int64_t", 11)
    y = tonumber(a + b)
  end
  assert(y == 34)
end

-- 6. kfold_int64shift: BSHL/BSHR/BSAR/BROL/BROR KINT64 KINT
do --- int64 shift kk
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", 23)
    y = tonumber(bit.lshift(a, 2))
  end
  assert(y == 92)
  for i=1,200 do
    local a = ffi.new("int64_t", 0x8000000000000000)
    y = tonumber(bit.rshift(a, 1))
  end
  assert(y == 0x4000000000000000)
end

-- 7. kfold_bnot64: BNOT KINT64
do --- int64 bnot
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", 23)
    y = tonumber(bit.bnot(a))
  end
  assert(y == -24)
end

-- 8. kfold_int64comp0: UGE any KINT64 (0 check)
do --- int64 comp0
  local y = 0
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
end

-- 9. kfold_intarith: ADD/SUB/MUL/BAND/BOR/BXOR KINT KINT (32-bit)
do --- int32 arith kk
  local y
  for i=1,200 do y = 23 + 11 end
  assert(y == 34)
  for i=1,200 do y = 23 - 11 end
  assert(y == 12)
  for i=1,200 do y = 23 * 11 end
  assert(y == 253)
  for i=1,200 do y = bit.band(0xaa, 0x55) end
  assert(y == 0)
  for i=1,200 do y = bit.bor(0xaa, 0x55) end
  assert(y == 0xff)
  for i=1,200 do y = bit.bxor(0xaa, 0x55) end
  assert(y == 0xff)
end

-- 10. kfold_intcomp: LT/GE/LE/GT/ULT/UGE/ULE/UGT KINT KINT (32-bit)
do --- int32 comp kk
  local y
  for i=1,200 do if 1 < 2 then y = 1 end end; assert(y == 1)
  for i=1,200 do if 1 >= 2 then y = 2 end end; assert(y == 1)
  for i=1,200 do if 1 <= 2 then y = 3 end end; assert(y == 3)
  for i=1,200 do if 1 > 2 then y = 4 end end; assert(y == 3)
end

-- 11. simplify_intsub_kleft: SUB KINT any  0 - i ==> -i
do --- int sub kleft
  local y
  for i=1,200 do y = 0 - i end
  assert(y == -200)
end

-- 12. simplify_intadd_k: ADD/ADDOV/SUBOV any KINT  i + 0 => i
do --- int add 0
  local y
  for i=1,200 do y = i + 0 end
  assert(y == 200)
  for i=1,200 do y = i * 1 end
  assert(y == 200)
  for i=1,200 do y = i * 0 end
  assert(y == 0)
  for i=1,200 do y = i * 2 end
  assert(y == 400)
end

-- 13. simplify_intadd_k64: ADD any KINT64  i + 0 => i
do --- int64 add 0
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", i)
    local z = ffi.new("int64_t", 0)
    y = tonumber(a + z)
  end
  assert(y == 200)
end

-- 14. simplify_intsub_k64: SUB any KINT64  i - 0 => i; i - k => i + (-k)
do --- int64 sub k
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
end

-- 15. simplify_intmul_k32: MULOV any KINT  i * k32 => i * (k & 0xffffffff)
do --- int mul k32
  local y
  for i=1,200 do
    local x
    if i < 101 then x = i * 0x10001 else x = i * 0x10001 end
    y = x
  end
  assert(y == 200 * 0x10001)
end

-- 16. simplify_numadd_negx: ADD NEG any  (-a) + b => b - a
do --- neg a + b (float)
  local y
  for i=1,200 do local a, b = i + 0.5, 2.5; y = (-a) + b end
  assert(math.abs(y - (-200.5 + 2.5)) < 1e-10)
end

-- 17. simplify_numsub_k: SUB any KNUM  x - 0 => x
do --- sub 0 float
  local y
  for i=1,200 do local a = i + 0.5; y = a - 0.0 end
  assert(math.abs(y - 200.5) < 1e-10)
end

-- 18. simplify_numsub_negk: SUB NEG KNUM  (-x) - k => (-k) - x
do --- neg x minus k
  local y
  for i=1,200 do local a = i + 0.5; y = (-a) - 5.0 end
  assert(math.abs(y - (-200.5 - 5.0)) < 1e-10)
end

-- 19. simplify_numsub_xneg: SUB any NEG  a - (-b) => a + b
do --- a minus neg b
  local y
  for i=1,200 do local a, b = i + 0.5, 2.5; y = a - (-b) end
  assert(math.abs(y - (200.5 + 2.5)) < 1e-10)
end

-- 20. simplify_nummuldiv_k: MUL/DIV any KNUM  x * 1 => x, x / 1 => x
do --- mul div 1 float
  local y
  for i=1,200 do local a = i + 0.5; y = a * 1.0 end
  assert(math.abs(y - 200.5) < 1e-10)
  for i=1,200 do local a = i + 0.5; y = a / 1.0 end
  assert(math.abs(y - 200.5) < 1e-10)
end

-- 21. simplify_nummuldiv_negk: MUL/DIV NEG KNUM  (-x) * k => -(x * k)
do --- neg x mul k
  local y
  for i=1,200 do local a = i + 0.5; y = (-a) * 2.0 end
  assert(math.abs(y - (-200.5 * 2.0)) < 1e-10)
end

-- 22. simplify_nummuldiv_negneg: MUL/DIV NEG NEG  (-x) * (-y) => x * y
do --- neg neg mul div
  local y
  for i=1,200 do local a, b = i + 0.5, 2.5; y = (-a) * (-b) end
  assert(math.abs(y - (200.5 * 2.5)) < 1e-10)
end

-- 23. kfold_conv_knum_int_num: CONV KNUM IRCONV_INT_NUM
do --- conv knum int num
  local y
  for i=1,200 do local a = 3.0; y = tonumber(a) end
  assert(y == 3)
end

-- 24. shortcut_conv_num_int: CONV any IRCONV_NUM_INT
do --- conv any num int
  local y
  for i=1,200 do y = 1 + 2.0 end
  assert(y == 3)
end

-- 25. simplify_conv_int_num: CONV INT IRCONV_NUM_INT (identity for ints)
do --- conv int num
  local y
  for i=1,200 do y = tonumber(i) end
  assert(y == 200)
end

do --- ldexp
  -- for i=1,100 do local m=23; local e=2; local y=math.ldexp(m, e) end assert(y==math.ldexp(23, 2))
end

-------------------------------------------------------------------------
-- Additional coverage: patterns requiring runtime operands (the target
-- fold rules below are only reached when operands are not loop-invariant
-- constants; otherwise earlier constant folding preempts them).
-------------------------------------------------------------------------

do --- cov numadd xneg runtime
  local y
  for i=1,200 do local a, b = i + 0.5, i + 1.5; y = a + (-b) end
  assert(y == -1.0)
end

do --- cov numsub xneg runtime
  local y
  for i=1,200 do local a, b = i + 0.5, i + 1.5; y = a - (-b) end
  assert(y == 402.0)
end

do --- cov nummuldiv k minus1
  local y
  for i=1,200 do local a = i + 0.5; y = a * (-1.0) end
  assert(y == -200.5)
end

do --- cov nummuldiv k 2
  local y
  for i=1,200 do local a = i + 0.5; y = a * 2.0 end
  assert(y == 401.0)
end

do --- cov nummuldiv k div2
  local y
  for i=1,200 do local a = i + 0.5; y = a / 2.0 end
  assert(y == 100.25)
end

do --- cov numpow k other
  local y
  for i=1,200 do local a = i + 0.5; y = a ^ 3.0 end
  assert(math.abs(y - 200.5^3) < 1e-3)
end

do --- cov fload str len snew
  local s = "hello world!"
  local y
  for i=1,200 do local sub = string.sub(s, 1, i % 5 + 1); y = #sub end
  assert(y == #string.sub(s, 1, 200 % 5 + 1))
end

do --- cov fload str len tostr
  local y
  for i=1,200 do local c = string.char(65 + i % 26); y = #c end
  assert(y == 1)
end

do --- cov fwd href tdup miss
  local y
  for i=1,200 do
    local t = {a = 1, b = 2}
    y = t["zzz"]
  end
  assert(y == nil)
end

do --- cov shift andk full + fallback
  local y
  for i=1,200 do
    local x = bit.bxor(i, -1)
    local b = i % 100
    y = bit.lshift(x, bit.band(b, 31))
  end
  assert(y == bit.lshift(bit.bxor(200, -1), bit.band(200 % 100, 31)))
  for i=1,200 do
    local x = bit.bxor(i, -1)
    local b = i % 100
    y = bit.lshift(x, bit.band(b, 7))
  end
  assert(y == bit.lshift(bit.bxor(200, -1), bit.band(200 % 100, 7)))
end

do --- cov strref snew runtime
  local s = "hello world"
  local y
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
end

do --- cov shift1 0 shift runtime
  local y
  for i=1,200 do local s = i % 32; y = bit.lshift(0, s) end
  assert(y == 0)
end

do --- cov shift2 minus1 sar runtime
  local y
  for i=1,200 do local s = i % 32; y = bit.arshift(-1, s) end
  assert(y == -1)
end

do --- cov intsub kleft runtime
  local y
  for i=1,200 do y = 0 - i end
  assert(y == -200)
end

do --- cov intmod kleft runtime
  local y
  for i=1,200 do y = 0 % i end
  assert(y == 0)
end

do --- cov minmax k runtime
  local y
  for i=1,200 do local x = bit.band(i, 255); y = math.max(math.max(x, 10), 20) end
  assert(y == math.max(math.max(bit.band(200, 255), 10), 20))
  for i=1,200 do local x = bit.band(i, 255); y = math.max(math.max(x, 20), 10) end
  assert(y == math.max(math.max(bit.band(200, 255), 20), 10))
end

do --- cov comm dup and minmax runtime
  local y
  for i=1,200 do local x = bit.band(i, 255); y = math.min(x, x) end
  assert(y == bit.band(200, 255))
  for i=1,200 do local x = bit.band(i, 255); y = bit.band(x, x) end
  assert(y == bit.band(200, 255))
end

do --- cov bxor self runtime
  local y
  for i=1,200 do local x = bit.band(i, 255); y = bit.bxor(x, x) end
  assert(y == 0)
end

do --- cov int64 div mod signed +ffi
  local y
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
end

do --- cov int64 div mod unsigned +ffi
  local y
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
end

do --- cov bswap64 +ffi
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", 1)
    y = tonumber(bit.bswap(a))
  end
  assert(y == 72057594037927936)
end

do --- cov conv u32 num +ffi
  local y
  for i=1,200 do
    local a = ffi.new("uint32_t", 0x80000000)
    y = tonumber(a)
  end
  assert(y == 2147483648.0)
end

do --- cov floor conv u32 +ffi
  local y
  for i=1,200 do
    local a = ffi.new("uint32_t", i)
    y = math.floor(tonumber(a))
  end
  assert(y == 200)
end

do --- cov int64comp0 nonzero +ffi
  local y = 0
  for i=1,200 do
    local a = ffi.new("uint64_t", i)
    if a >= 1 then y = y + 1 end
  end
  assert(y == 200)
end

do --- cov prof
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

do --- cov reassoc dup runtime
  local y
  for i=1,200 do
    local x = bit.band(i, 255)
    local z = bit.band(i + 1, 255)
    y = bit.band(bit.band(x, z), x)
  end
  assert(y == bit.band(bit.band(bit.band(200,255), bit.band(201,255)), bit.band(200,255)))
end

do --- cov reassoc bxor runtime
  local y
  for i=1,200 do
    local x = bit.band(i, 255)
    local z = bit.band(i + 1, 255)
    y = bit.bxor(bit.bxor(x, z), z)
  end
  assert(y == bit.band(200, 255))
end

do --- cov subsub rightcancel float
  local y
  for i=1,200 do local a, b, c = i+0.5, i+1.5, i+2.5; y = a-(b-c) end
  assert(math.abs(y - (200.5-(201.5-202.5))) < 1e-9)
end

do --- cov subadd rightcancel float
  local y
  for i=1,200 do local a, b, c = i+0.5, i+1.5, i+2.5; y = a-(b+c) end
  assert(math.abs(y - (200.5-(201.5+202.5))) < 1e-9)
end

do --- cov subsub leftcancel float
  local y
  for i=1,200 do local a, b, c = i+0.5, i+1.5, i+2.5; y = (a-b)-c end
  assert(math.abs(y - ((200.5-201.5)-202.5)) < 1e-9)
end

do --- cov subadd leftcancel float
  local y
  for i=1,200 do local a, b, c = i+0.5, i+1.5, i+2.5; y = (a+b)-c end
  assert(math.abs(y - ((200.5+201.5)-202.5)) < 1e-9)
end

do --- cov subaddadd cancel float
  local y
  for i=1,200 do local a, b, c = i+0.5, i+1.5, i+2.5; y = (a+b)-(a+c) end
  assert(math.abs(y - ((200.5+201.5)-(200.5+202.5))) < 1e-9)
end

do --- cov shift ik zero runtime
  local y
  for i=1,200 do local x = bit.band(i, 255); y = bit.lshift(x, 0) end
  assert(y == bit.band(200, 255))
end

do --- cov shift ik bror to brol runtime
  local y
  for i=1,200 do local x = bit.band(i, 255); y = bit.ror(x, 2) end
  assert(y == bit.ror(bit.band(200, 255), 2))
end

do --- cov shiftk andk fallback runtime
  local y
  for i=1,200 do local a = bit.band(i, 255); local b = bit.band(i + 1, 15); y = bit.lshift(bit.band(a, b), 3) end
  assert(y == bit.lshift(bit.band(bit.band(200, 255), bit.band(201, 15)), 3))
end

do --- cov snew empty runtime base
  local s = "hello"
  local y
  for i=1,200 do y = string.sub(s, 3, 2) end
  assert(y == "")
end

do --- cov reassoc shift overflow lshift
  local y
  for i=1,200 do local x = bit.band(i, 255); y = bit.lshift(bit.lshift(x, 16), 16) end
  assert(y == 0)
end

do --- cov reassoc shift overflow ashr
  local y
  for i=1,200 do local x = bit.band(i, 255); y = bit.arshift(bit.arshift(x, 16), 16) end
  assert(y == bit.arshift(bit.arshift(bit.band(200,255), 16), 16))
end

do --- cov reassoc shift overflow rol
  local y
  for i=1,200 do local x = bit.band(i, 255); y = bit.rol(bit.rol(x, 16), 16) end
  assert(y == bit.rol(bit.rol(bit.band(200,255), 16), 16))
end

do --- cov reassoc shift fallback runtime count
  local y
  for i=1,200 do local x = bit.band(i, 255); local s = i % 8; y = bit.lshift(bit.lshift(x, s), 3) end
  assert(y == bit.lshift(bit.lshift(bit.band(200,255), 200%8), 3))
end

do --- cov merge eqne snew len6
  local s = "hello world!"
  local ok = true
  for i=1,200 do ok = (string.sub(s, 1, 6) == "hello!") end
  assert(ok == (string.sub(s, 1, 6) == "hello!"))
end

do --- cov fpcall2 atan2 runtime
  local y
  for i=1,200 do local a, b = i + 0.5, i + 1.5; y = math.atan2(a, b) end
  assert(math.abs(y - math.atan2(200.5, 201.5)) < 1e-9)
end

do --- cov intcomp ult u32 const +ffi
  local y = 0
  for i=1,200 do
    local a = ffi.new("uint32_t", 1)
    local b = ffi.new("uint32_t", 2)
    if a < b then y = y + 1 end
  end
  assert(y == 200)
end

do --- cov intovarith overflow
  local y
  for i=1,200 do y = 1073741824 + 1073741824 end
  assert(y == 2147483648.0)
end

do --- cov conv kint ext i16 +ffi
  local y
  for i=1,200 do
    local a = ffi.new("int16_t", -2)
    y = tonumber(a)
  end
  assert(y == -2)
end

do --- cov conv kint64 int32 +ffi
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", 0x123456789ABC)
    y = tonumber(ffi.cast("int32_t", a))
  end
  assert(y == tonumber(ffi.cast("int32_t", ffi.new("int64_t", 0x123456789ABC))))
end

do --- cov conv kint ext u16 +ffi
  local y
  for i=1,200 do
    local a = ffi.new("uint16_t", 0xFFFF)
    y = tonumber(a)
  end
  assert(y == 0xFFFF)
end

do --- cov int64 pow signed +ffi
  local y
  for i=1,200 do
    local a = ffi.new("int64_t", 2)
    local b = ffi.new("int64_t", 3)
    y = tonumber(a ^ b)
  end
  assert(y == 8)
end

do --- cov int64 pow unsigned +ffi
  local y
  for i=1,200 do
    local a = ffi.new("uint64_t", 2)
    local b = ffi.new("uint64_t", 3)
    y = tonumber(a ^ b)
  end
  assert(y == 8)
end

do --- cov u32 ge const attempt +ffi
  local z = 0
  for i=1,200 do
    local a = ffi.new("uint32_t", 2)
    local b = ffi.new("uint32_t", 1)
    if a >= b then z = z + 1 end
  end
  assert(z == 200)
end

do --- cov fmt d x f c s +ffi
  local y
  for i=1,200 do y = string.format("%d", 42) end; assert(y == "42")
  for i=1,200 do y = string.format("%x", 255) end; assert(y == "ff")
  for i=1,200 do y = string.format("%f", 1.5) end; assert(y == "1.500000")
  for i=1,200 do y = string.format("%c", 65) end; assert(y == "A")
  for i=1,200 do y = string.format("%s", "hi") end; assert(y == "hi")
end

do --- cov bufstr concat chains
  local y
  for i=1,200 do y = table.concat({"a","b","c"}) end; assert(y == "abc")
  for i=1,200 do y = table.concat({1,2,3}) end; assert(y == "123")
  for i=1,200 do y = "a".."b".."c" end; assert(y == "abc")
end

do --- cov bufput op rep
  local y
  for i=1,200 do y = string.upper("abc") end; assert(y == "ABC")
  for i=1,200 do y = string.lower("ABC") end; assert(y == "abc")
  for i=1,200 do y = string.reverse("abc") end; assert(y == "cba")
  for i=1,200 do y = string.rep("ab", 3) end; assert(y == "ababab")
end

do --- cov shortcut round sqrt
  local y
  for i=1,200 do local a = i + 0.5; y = math.floor(math.sqrt(a)) end
  assert(y == math.floor(math.sqrt(200.5)))
end

do --- cov fload tab asize const
  local y
  for i=1,200 do local t = {1,2,3,4,5,6,7,8}; y = #t end
  assert(y == 8)
end

do --- cov href tnew miss
  local y
  for i=1,200 do local t = {}; y = t["zzz"] end
  assert(y == nil)
end

do --- cov barrier tnew store
  local t = {}
  for i=1,200 do local u = {}; u[1] = i; t[i] = u end
  assert(t[200][1] == 200)
end

do --- cov abc fwd lbound
  local t = {}
  for i=1,64 do t[i] = i end
  local y = 0
  for i=2,200 do y = y + (t[(i - 1) + 1] or 0) end
  assert(y == 2079)
end

do --- cov abc invar
  local n = 8
  local a = {}
  for i=1,n do a[i] = i end
  local y = 0
  for j=1,200 do for i=1,n do y = y + a[i] end end
  assert(y == 200 * 36)
end

do --- cov uref closure upvalue
  local up = 0
  local function get() return up end
  local y
  for i=1,200 do y = get() end
  assert(y == 0)
end

do --- cov uref two closures
  local up = 5
  local function a() return up end
  local function b() return up end
  local y
  for i=1,200 do y = a() + b() end
  assert(y == 10)
end

do --- cov cdata sizeof type +ffi
  local ct = ffi.typeof("int")
  local y
  for i=1,200 do y = ffi.sizeof(ct) end
  assert(y == 4)
end

do --- cov int64 andor attempt +ffi
  local y
  for i=1,200 do
    local a = ffi.new("uint64_t", i)
    y = tonumber(bit.band(bit.bor(a, 1), 0xffffffffffffffff))
  end
  assert(y == tonumber(bit.band(bit.bor(200, 1), 0xffffffffffffffff)))
end

do --- cov merge eqne NE runtime len
  local s = "hello"
  local ok = true
  for i=1,200 do ok = string.sub(s, 1, i % 5 + 1) ~= "hello" end
  assert(ok == (string.sub(s, 1, 200 % 5 + 1) ~= "hello"))
end

do --- cov merge eqne NE len mismatch
  local s = "hello"
  local ok = false
  for i=1,200 do ok = string.sub(s, 1, 2) ~= "xyz" end
  assert(ok == true)
end

do --- cov strcmp substring
  local s = "aab"
  local ok = false
  for i=1,200 do ok = string.sub(s, 1, 1) < string.sub(s, 1, 2) end
  assert(ok == true)
end

do --- int64 conv conv +ffi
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
end

do --- num comparisons
  -- On a dualnum build literal comparisons are resolved before IR is
  -- emitted. The modulo equivalence loop below is unrolled and reaches
  -- kfold_numcomp with KNUM/KNUM operands.
  local floor = math.floor
  local n = 0
  for x=-5,5,0.25 do
    for y=-5,5,0.25 do
      if y ~= 0 then
        assert(x%y == x-floor(x/y)*y)
        n = n + 1
      end
    end
  end
  assert(n == 1640)
end
