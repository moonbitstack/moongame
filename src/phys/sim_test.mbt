// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "lerp_pose interpolates and physics snapshot restores exact hash" {
  let mid = @phys.lerp_pose((0.0, 0.0), (10.0, 20.0), 0.25)
  assert_eq(mid, (2.5, 5.0))

  let w = @p2d.World2D::new()
  let _ = @phys.add_circle(w, 0.0, 10.0, 1.0, 0.5)
  let snap = @phys.snapshot_2d(w)
  let h0 = @phys.state_hash_2d(w)
  w.step(0.1)
  assert_true(@phys.state_hash_2d(w) != h0)
  @phys.restore_2d(w, snap)
  assert_eq(@phys.state_hash_2d(w), h0)
}

///|
test "NavWorld finds path and AiBrain ticks" {
  let nav = @phys.NavWorld::grid(4, 4, 1.0)
  let path = nav.find_path_2d(0.5, 0.5, 3.5, 3.5)
  assert_true(path.length() > 0)

  let brain = @phys.AiBrain::new(initial=1)
  assert_eq(brain.tick(), 1)
  assert_eq(brain.tick(), 2)
}
