// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "moongame law invariants" {
  assert_true(@laws.law_fixed_remainder_bound(8, 16))
  assert_true(@laws.law_stage_order_strict(0, 3))
  assert_true(@laws.law_reload_gen_increases(1, 2))
  assert_true(@laws.law_plugin_count_monotone(2, 5))
  assert_true(@laws.law_substeps_nonneg(0))
  assert_true(@laws.law_overstep_alpha_bounds(5, 16))
  assert_true(@laws.law_handle_gen_rejects_stale(1, 2))
  assert_true(@laws.law_deadzone_zero_inside(10, 20))
  assert_true(@laws.law_deadzone_monotone_pos(30, 50, 20))
  assert_true(@laws.law_batch_call_reduction(100))
  assert_true(@laws.law_cascade_depth_bounded(3, 32))
  assert_true(@laws.law_rollback_frame_monotone(10, 12, 15))
}
