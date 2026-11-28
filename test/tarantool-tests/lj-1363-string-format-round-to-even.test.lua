local tap = require('tap')

-- Test file to demonstrate LuaJIT's incorrect rounding of
-- FP numbers in `string.format()` with limited precision.
-- See also: [1].
-- 1. https://github.com/LuaJIT/LuaJIT/issues/1363.

-- Without the patch, the round-to-away rule is used instead
-- of round-to-even. See IEEE 754-2008 [2, 4.3.1] for details.
-- 2. https://pub.sergev.org/doc/ieee754-2008.pdf.

local test = tap.test('lj-1363-string-format-round-to-even')

-- Each value is an exactly representable binary fraction
-- (k / 2^n), so its decimal expansion terminates. When the digit
-- right after the last one to output is '5' and all the
-- following digits are zeroes, the value is exactly halfway
-- between the two nearest results and must be rounded to even.
local even_is_down_at_1 = 0x1p-2 -- 0.25
local even_is_down_at_4 = 0x1p-5 -- 0.03125
local even_is_up_at_1 = 0x3p-2 -- 0.75
local even_is_up_at_4 = 0x3p-5 -- 0.09375
local round_to_even = {
  -- Results of rounding to the lower even value are wrong
  -- without the patch.
  {'%.1f', even_is_down_at_1, '0.2'},
  {'%.0e', even_is_down_at_1, '2e-01'},
  {'%.4f', even_is_down_at_4, '0.0312'},
  {'%.2e', even_is_down_at_4, '3.12e-02'},
  -- Results of rounding to the upper even value are the same as
  -- the results of round-to-away. These cases don't fail without
  -- the patch, but they are required to test the round-to-even
  -- implementation.
  {'%.1f', even_is_up_at_1, '0.8'},
  {'%.0e', even_is_up_at_1, '8e-01'},
  {'%.4f', even_is_up_at_4, '0.0938'},
  {'%.2e', even_is_up_at_4, '9.38e-02'},
}

-- Values that are not exactly halfway must be rounded up or down
-- to the nearest result. Test cases to check regression.
local round_to_nearest = {
  {'%.4f', 0.0312500000001, '0.0313'},
  {'%.4f', 0.0312499999999, '0.0312'},
  {'%.2e', 0.0312500000001, '3.13e-02'},
  {'%.2e', 0.0312499999999, '3.12e-02'},
}

-- `%f` of values below the output precision must yield zero.
-- Regression test for the follow-up fix of [1].
-- See also: [3].
-- luacheck: ignore 631
-- 3. https://github.com/LuaJIT/LuaJIT/issues/1363#issuecomment-7241198326.
local max_fprec_fmt = '%.99f'
local max_fprec_zero = ('0.%s'):format(string.rep('0', 99))
local below_precision = {
  -- Boundary: still correct without the fix.
  {max_fprec_fmt, 1e-152, max_fprec_zero},
  -- Corrupt without the fix (375000000000000000.000000...).
  {max_fprec_fmt, 1e-153, max_fprec_zero},
  -- Corrupt without the fix (781250000000000000.000000...).
  {max_fprec_fmt, 1e-154, max_fprec_zero},
  -- Minimum positive denormalized value: corrupt without the fix.
  {max_fprec_fmt, 0x0.0000000000001p-1022, max_fprec_zero},
}

test:plan(#round_to_even + #round_to_nearest + #below_precision)

for _, case in ipairs(round_to_even) do
  test:is(string.format(case[1], case[2]), case[3],
          ('%s of %g is rounded to even (%s)')
            :format(case[1], case[2], case[3]))
end

for _, case in ipairs(round_to_nearest) do
  test:is(string.format(case[1], case[2]), case[3],
          ('%s of %g is rounded to nearest (%s)')
            :format(case[1], case[2], case[3]))
end

for _, case in ipairs(below_precision) do
  test:is(string.format(case[1], case[2]), case[3],
          ('%s of %g is zero (%s)')
            :format(case[1], case[2], case[3]))
end

test:done(true)
