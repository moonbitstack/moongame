// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
priv struct ReplacePhysicsPlugin {
  id : String
}

///|
impl @spec.Plugin for ReplacePhysicsPlugin with fn name(self) {
  self.id
}

///|
impl @spec.Plugin for ReplacePhysicsPlugin with fn register(_self, _reg) {
  ()
}

///|
test "PluginGroupBuilder supports disable, replace, and presets" {
  let builder = @spec.PluginGroup::build_group(
    @spec.PresetGroup::new(@spec.PresetKind::Default2d),
  )
  assert_eq(builder.enabled_count(), 7)
  let _ = builder.disable("moongame.light2d")
  assert_eq(builder.enabled_count(), 6)
  let replacement : ReplacePhysicsPlugin = { id: "custom.physics", }
  let _ = builder.replace("moongame.physics", replacement)
  let plugins = builder.build()
  assert_eq(plugins.length(), 6)
  assert_eq(plugins[2].name(), "custom.physics")

  let headless = @spec.PluginGroup::build_group(
    @spec.PresetGroup::new(@spec.PresetKind::Headless),
  ).build()
  assert_eq(headless.length(), 3)
  let d3 = @spec.PluginGroup::build_group(
    @spec.PresetGroup::new(@spec.PresetKind::Default3d),
  ).build()
  assert_eq(d3.length(), 9)
}

///|
test "Time overstep_alpha stays inside [0, 1) and Transform3D composes" {
  let t = @spec.Time::new(fixed_dt=0.02)
  assert_eq(t.advance(0.01), 0)
  let a = t.overstep_alpha()
  assert_true((a - 0.5).abs() < 1.0e-9)
  assert_true(a >= 0.0 && a < 1.0)

  let parent : @spec.Transform3D = {
    x: 10.0,
    y: 0.0,
    z: 0.0,
    rx: 0.0,
    ry: 0.0,
    rz: 0.0,
    sx: 2.0,
    sy: 2.0,
    sz: 2.0,
  }
  let child : @spec.Transform3D = {
    ..@spec.Transform3D::identity(),
    x: 3.0,
    y: 4.0,
  }
  let world = @spec.Transform3D::compose(parent, child)
  assert_eq(world.x, 16.0)
  assert_eq(world.y, 8.0)
  let mid = @spec.Transform3D::lerp(@spec.Transform3D::identity(), child, 0.5)
  assert_eq(mid.x, 1.5)
  assert_eq(mid.y, 2.0)
}
