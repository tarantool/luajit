local tap = require('tap')

-- Test file to demonstrate LuaJIT's incorrect rounding of
-- FP numbers in `string.format()` with limited precision.
-- See also: https://github.com/LuaJIT/LuaJIT/issues/1363.

-- Without the patch, the round-to-away rule is used instead
-- of round-to-even. See IEEE 754-2008 [1, 4.3.1] for details.
-- 1. https://pub.sergev.org/doc/ieee754-2008.pdf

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

test:plan(#round_to_even + #round_to_nearest)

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

test:done(true)
