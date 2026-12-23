// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "moongame law invariants" {
  assert_true(@laws.law_fixed_remainder_bound(8, 16))
  assert_true(@laws.law_stage_order_strict(0, 3))
  assert_true(@laws.law_reload_gen_increases(1, 2))
  assert_true(@laws.law_plugin_count_monotone(2, 5))
  assert_true(@laws.law_substeps_nonneg(0))
}
