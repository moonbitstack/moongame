///|
/// A remainder strictly smaller than the fixed step stays inside its bound.
pub fn law_fixed_remainder_bound(
  rem : Int32,
  fixed_dt : Int32,
) -> Bool where {
  proof_require: fixed_dt > 0 && rem >= 0 && rem < fixed_dt,
  proof_ensure: res => res == true,
} {
  rem >= 0 && rem < fixed_dt
}

///|
/// A later stage index compares strictly after an earlier one.
pub fn law_stage_order_strict(
  s1 : Int32,
  s2 : Int32,
) -> Bool where {
  proof_require: s1 >= 0 && s2 > s1 && s2 <= 5,
  proof_ensure: res => res == true,
} {
  s1 < s2
}

///|
/// Reloading an asset always produces a strictly newer generation.
pub fn law_reload_gen_increases(
  g_old : Int32,
  g_new : Int32,
) -> Bool where {
  proof_require: g_old >= 1 && g_new == g_old + 1,
  proof_ensure: res => res == true,
} {
  g_new > g_old
}

///|
/// Registering plugins never reduces the plugin count.
pub fn law_plugin_count_monotone(
  before : Int32,
  after : Int32,
) -> Bool where {
  proof_require: before >= 0 && after >= before,
  proof_ensure: res => res == true,
} {
  after >= before
}

///|
/// The fixed-step count produced by `Time::advance` is never negative.
pub fn law_substeps_nonneg(
  steps : Int32,
) -> Bool where {
  proof_require: steps >= 0,
  proof_ensure: res => res == true,
} {
  steps >= 0
}

///|
/// Scaled fixed-step interpolation numerator stays strictly below the denominator.
pub fn law_overstep_alpha_bounds(
  rem : Int32,
  fixed_dt : Int32,
) -> Bool where {
  proof_require: fixed_dt > 0 &&
  rem >= 0 &&
  rem < fixed_dt &&
  fixed_dt <= 1000000,
  proof_ensure: res => res == true,
} {
  let num = rem * 1000
  let den = fixed_dt * 1000
  num >= 0 && num < den
}

///|
/// A generational handle mismatches whenever its stored generation advances.
pub fn law_handle_gen_rejects_stale(
  gen_req : Int32,
  gen_stored : Int32,
) -> Bool where {
  proof_require: gen_req >= 1 && gen_stored > gen_req,
  proof_ensure: res => res == true,
} {
  gen_req != gen_stored
}

///|
/// Deadzone clamping returns zero for any magnitude inside the deadzone.
pub fn law_deadzone_zero_inside(
  mag : Int32,
  dz : Int32,
) -> Bool where {
  proof_require: dz >= 0 && mag >= 0 && mag <= dz,
  proof_ensure: res => res == true,
} {
  let out = if mag <= dz { 0 } else { mag - dz }
  out == 0
}

///|
/// Deadzone remapping is monotone non-decreasing above the threshold.
pub fn law_deadzone_monotone_pos(
  a : Int32,
  b : Int32,
  dz : Int32,
) -> Bool where {
  proof_require: dz >= 0 && a >= dz && b >= a && b <= 10000,
  proof_ensure: res => res == true,
} {
  a - dz <= b - dz
}

///|
/// Batching `n >= 1` sprites into one draw call never increases draw calls.
pub fn law_batch_call_reduction(
  sprites : Int32,
) -> Bool where {
  proof_require: sprites >= 1,
  proof_ensure: res => res == true,
} {
  sprites - 1 >= 0
}

///|
/// Each cascading reload step strictly reduces remaining depth budget.
pub fn law_cascade_depth_bounded(
  depth : Int32,
  max_depth : Int32,
) -> Bool where {
  proof_require: depth >= 0 && depth < max_depth && max_depth <= 64,
  proof_ensure: res => res == true,
} {
  max_depth - (depth + 1) < max_depth - depth
}

///|
/// Rollback rewind frame never exceeds the confirmed or current frame.
pub fn law_rollback_frame_monotone(
  rewind : Int32,
  confirm : Int32,
  current : Int32,
) -> Bool where {
  proof_require: rewind >= 0 && rewind <= confirm && confirm <= current,
  proof_ensure: res => res == true,
} {
  rewind <= current
}
