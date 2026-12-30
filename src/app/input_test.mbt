// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "InputMap handles edge triggers, buffer window, deadzone, and bitmask" {
  let (zx, zy) = @app.apply_deadzone(0.05, 0.05, 0.2)
  assert_eq(zx, 0.0)
  assert_eq(zy, 0.0)
  let (ax, ay) = @app.apply_deadzone(0.6, 0.0, 0.2)
  assert_true((ax - 0.5).abs() < 1.0e-9)
  assert_eq(ay, 0.0)

  let map = @app.InputMap::new(buffer_frames=2)
  map.bind("jump", ["Space", "W"])
  map.bind("fire", ["J"])

  map.update(["Space"])
  assert_true(map.state("jump").just_pressed())
  assert_true(map.state("jump").is_buffered())
  assert_eq(map.pack_bits(["jump", "fire"]), 1U)

  map.update([])
  assert_true(map.state("jump").just_released())
  assert_true(map.state("jump").is_buffered())
  assert_eq(map.pack_bits(["jump", "fire"]), 0U)

  map.update([])
  map.update([])
  assert_false(map.state("jump").is_buffered())
}

///|
test "WindowConfig resolve, add_group, and HeadlessRunner" {
  let win = @app.WindowConfig::resolve(width=1920, height=1080, vsync=false)
  assert_eq(win.width, 1920)
  assert_eq(win.height, 1080)
  assert_eq(win.vsync, false)

  let app = @app.App::new(fixed_dt=0.02)
  let added = app.add_group(@spec.PresetGroup::new(@spec.PresetKind::Headless))
  assert_eq(added, 3)
  assert_true(app.has_plugin("moongame.core"))
  assert_false(app.has_plugin("moongame.render3d"))

  let runner = @app.HeadlessRunner::new(app)
  let steps = runner.run_frames(5, 0.02)
  assert_eq(steps, 5)
  assert_eq(runner.frames_run, 5)
  assert_eq(runner.total_substeps, 5)
}
