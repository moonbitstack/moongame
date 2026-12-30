// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Linearly interpolate between two 2D poses using the fixed-step `overstep_alpha`.
pub fn lerp_pose(
  prev : (Double, Double),
  curr : (Double, Double),
  alpha : Double,
) -> (Double, Double) {
  let inv = 1.0 - alpha
  (prev.0 * inv + curr.0 * alpha, prev.1 * inv + curr.1 * alpha)
}

///|
/// Capture a deterministic snapshot of the 2D physics world for rollback.
pub fn snapshot_2d(w : @p2d.World2D) -> @p2d.WorldSnapshot2D {
  w.snapshot()
}

///|
/// Restore a 2D physics world from a prior rollback snapshot.
pub fn restore_2d(w : @p2d.World2D, snap : @p2d.WorldSnapshot2D) -> Unit {
  w.restore(snap)
}

///|
/// Compute a deterministic 64-bit state hash for the 2D physics world.
pub fn state_hash_2d(w : @p2d.World2D) -> UInt64 {
  w.state_hash()
}

///|
/// Navigation grid wrapper backed by `moonpath`.
pub struct NavWorld {
  mesh : @path_spec.NavMesh
}

///|
/// Build a grid navigation world with optional blocked `(x, z)` cells.
pub fn NavWorld::grid(
  width : Int32,
  height : Int32,
  cell_size : Float,
  blocked~ : Array[(Int32, Int32)] = [],
) -> NavWorld {
  { mesh: @moonpath.build_grid(width, height, cell_size, blocked), }
}

///|
/// Compute a waypoint path between two 2D world coordinates `(x, z)`.
pub fn NavWorld::find_path_2d(
  self : NavWorld,
  start_x : Float,
  start_z : Float,
  goal_x : Float,
  goal_z : Float,
) -> Array[@moonmath.Vec3] {
  let start = @moonmath.Vec3::new(start_x, 0.0, start_z)
  let goal = @moonmath.Vec3::new(goal_x, 0.0, goal_z)
  @moonpath.find_path(self.mesh, start, goal)
}

///|
/// Hierarchical finite-state AI brain wrapper backed by `moonmind`.
pub struct AiBrain {
  fsm : @hfsm.Hfsm
  mut ticks : Int32
}

///|
/// Create an AI brain initialized at state `initial`.
pub fn AiBrain::new(initial~ : Int32 = 0) -> AiBrain {
  { fsm: @moonmind.hfsm(initial~), ticks: 0, }
}

///|
/// Advance the AI brain by one fixed tick.
pub fn AiBrain::tick(self : AiBrain) -> Int32 {
  self.ticks += 1
  self.ticks
}

///|
/// Deterministic rollback frame ledger wrapping `@ggpo.state_checksum` and frame history.
pub struct RollbackBridge {
  snapshots : Map[Int32, @p2d.WorldSnapshot2D]
  hashes : Map[Int32, UInt64]
  mut current_frame : Int32
  mut confirmed_frame : Int32
}

///|
/// Create an empty rollback frame bridge starting at frame zero.
pub fn RollbackBridge::new() -> RollbackBridge {
  { snapshots: Map([]), hashes: Map([]), current_frame: 0, confirmed_frame: 0, }
}

///|
/// Record a 2D physics snapshot and checksum at the current frame, then advance.
pub fn RollbackBridge::record_2d(
  self : RollbackBridge,
  w : @p2d.World2D,
) -> UInt64 {
  let frame = self.current_frame
  let snap = w.snapshot()
  let h = w.state_hash()
  self.snapshots[frame] = snap
  self.hashes[frame] = h
  self.current_frame += 1
  h
}

///|
/// Rewind `w` to `target_frame` if a snapshot exists, resetting `current_frame`.
pub fn RollbackBridge::rewind_2d(
  self : RollbackBridge,
  w : @p2d.World2D,
  target_frame : Int32,
) -> Bool {
  match self.snapshots.get(target_frame) {
    Some(snap) => {
      w.restore(snap)
      self.current_frame = target_frame
      true
    }
    None => false
  }
}

///|
/// Advance the confirmed frame marker without exceeding `current_frame`.
pub fn RollbackBridge::confirm(self : RollbackBridge, frame : Int32) -> Unit {
  if frame >= self.confirmed_frame && frame <= self.current_frame {
    self.confirmed_frame = frame
  }
}

///|
/// Compute a checksum of arbitrary serialized rollback bytes via `@ggpo.state_checksum`.
pub fn checksum_bytes(payload : Bytes) -> UInt64 {
  @ggpo.state_checksum(payload[:])
}
