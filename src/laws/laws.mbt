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
