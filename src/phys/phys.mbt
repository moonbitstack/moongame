// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Add a dynamic circle body to a 2D world.
pub fn add_circle(
  w : @p2d.World2D,
  x : Double,
  y : Double,
  mass : Double,
  r : Double,
) -> Int32 {
  w.add_body(@p2d.Body2D::dynamic(x, y, mass, @spec.Shape2D::Circle(r)))
}

///|
/// Captured 2D rigid-body pose used for fixed-step render interpolation.
#derive(Eq, Debug)
pub(all) struct Pose2D {
  x : Double
  y : Double
  rot : Double
}

///|
/// Linearly interpolate two 2D poses using `overstep_alpha`.
pub fn Pose2D::lerp(prev : Pose2D, curr : Pose2D, alpha : Double) -> Pose2D {
  let inv = 1.0 - alpha
  {
    x: prev.x * inv + curr.x * alpha,
    y: prev.y * inv + curr.y * alpha,
    rot: prev.rot * inv + curr.rot * alpha,
  }
}

///|
/// Captured 3D rigid-body position used for fixed-step render interpolation.
#derive(Eq, Debug)
pub(all) struct Pose3D {
  x : Double
  y : Double
  z : Double
}

///|
/// Linearly interpolate two 3D poses using `overstep_alpha`.
pub fn Pose3D::lerp(prev : Pose3D, curr : Pose3D, alpha : Double) -> Pose3D {
  let inv = 1.0 - alpha
  {
    x: prev.x * inv + curr.x * alpha,
    y: prev.y * inv + curr.y * alpha,
    z: prev.z * inv + curr.z * alpha,
  }
}

///|
/// Contact event emitted when two rigid bodies overlap during a physics step.
#derive(Eq, Debug)
pub(all) struct CollisionEvent {
  body_a : Int32
  body_b : Int32
}

///|
/// Ray intersection distance hit against a collider body.
#derive(Eq, Debug)
pub(all) struct RayHit {
  body_id : Int32
  t : Double
}

///|
/// Managed 2D physics simulation with pose interpolation, raycasts, and collision events.
pub struct Physics2D {
  world : @p2d.World2D
  prev_poses : Array[Pose2D]
  events : Array[CollisionEvent]
}

///|
/// Create a 2D physics simulation with optional gravity `(gx, gy)`.
pub fn Physics2D::new(gx~ : Double = 0.0, gy~ : Double = -9.81) -> Physics2D {
  { world: @p2d.World2D::new(gx~, gy~), prev_poses: [], events: [], }
}

///|
/// Add a dynamic circle body and track its previous pose for interpolation.
pub fn Physics2D::add_circle(
  self : Physics2D,
  x : Double,
  y : Double,
  mass : Double,
  r : Double,
) -> Int32 {
  let id = add_circle(self.world, x, y, mass, r)
  self.prev_poses.push({ x, y, rot: 0.0, })
  id
}

///|
/// Add a static axis-aligned box body `(half_w, half_h)`.
pub fn Physics2D::add_static_box(
  self : Physics2D,
  x : Double,
  y : Double,
  half_w : Double,
  half_h : Double,
) -> Int32 {
  let id = self.world.add_body(
    @p2d.Body2D::static_body(x, y, @spec.Shape2D::Box2(half_w, half_h)),
  )
  self.prev_poses.push({ x, y, rot: 0.0, })
  id
}

///|
/// Advance the 2D world by one fixed step and record overlapping body pairs.
pub fn Physics2D::step(self : Physics2D, dt : Double) -> Unit {
  self.prev_poses.clear()
  for b in self.world.bodies {
    self.prev_poses.push({ x: b.x, y: b.y, rot: b.rot, })
  }
  self.world.step(dt)
  self.events.clear()
  let n = self.world.bodies.length()
  for i = 0; i < n; i = i + 1 {
    for j = i + 1; j < n; j = j + 1 {
      match @p2d.collide_2d(i, j, self.world.bodies[i], self.world.bodies[j]) {
        Some(_) => self.events.push({ body_a: i, body_b: j, })
        None => ()
      }
    }
  }
}

///|
/// Return interpolated visual poses blended by `alpha` in `[0.0, 1.0)`.
pub fn Physics2D::interpolated_poses(
  self : Physics2D,
  alpha : Double,
) -> Array[Pose2D] {
  let out : Array[Pose2D] = []
  let n = self.world.bodies.length()
  for i = 0; i < n; i = i + 1 {
    let b = self.world.bodies[i]
    let curr : Pose2D = { x: b.x, y: b.y, rot: b.rot, }
    let prev = if i < self.prev_poses.length() {
      self.prev_poses[i]
    } else {
      curr
    }
    out.push(Pose2D::lerp(prev, curr, alpha))
  }
  out
}

///|
/// Cast a 2D ray against all circle bodies and return the closest hit.
pub fn Physics2D::raycast_circle(
  self : Physics2D,
  ox : Double,
  oy : Double,
  dx : Double,
  dy : Double,
) -> RayHit? {
  let mut best : RayHit? = None
  for i = 0; i < self.world.bodies.length(); i = i + 1 {
    let b = self.world.bodies[i]
    match b.shape {
      @spec.Shape2D::Circle(r) =>
        match @p2d.raycast_circle2(ox, oy, dx, dy, b.x, b.y, r) {
          Some(t) =>
            match best {
              Some(cur) => if t < cur.t { best = Some({ body_id: i, t, }) }
              None => best = Some({ body_id: i, t, })
            }
          None => ()
        }
      _ => ()
    }
  }
  best
}

///|
/// Drain collision events recorded on the latest step.
pub fn Physics2D::drain_events(self : Physics2D) -> Array[CollisionEvent] {
  let out = self.events.copy()
  self.events.clear()
  out
}

///|
/// Capture a deterministic snapshot of this 2D simulation.
pub fn Physics2D::snapshot(self : Physics2D) -> @p2d.WorldSnapshot2D {
  self.world.snapshot()
}

///|
/// Restore this 2D simulation from a snapshot.
pub fn Physics2D::restore(
  self : Physics2D,
  snap : @p2d.WorldSnapshot2D,
) -> Unit {
  self.world.restore(snap)
}

///|
/// Compute the deterministic 64-bit state hash of this 2D simulation.
pub fn Physics2D::state_hash(self : Physics2D) -> UInt64 {
  self.world.state_hash()
}

///|
/// Managed 3D physics simulation backed by `@p3d.World3D`.
pub struct Physics3D {
  world : @p3d.World3D
  prev_poses : Array[Pose3D]
}

///|
/// Create a 3D physics simulation with optional gravity `(gx, gy, gz)`.
pub fn Physics3D::new(
  gx~ : Double = 0.0,
  gy~ : Double = -9.81,
  gz~ : Double = 0.0,
) -> Physics3D {
  { world: @p3d.World3D::new(gx~, gy~, gz~), prev_poses: [], }
}

///|
/// Add a dynamic sphere body to the 3D world.
pub fn Physics3D::add_sphere(
  self : Physics3D,
  x : Double,
  y : Double,
  z : Double,
  mass : Double,
  radius : Double,
) -> Int32 {
  let id = self.world.add_body(
    @p3d.Body3D::dynamic(x, y, z, mass, @spec.Shape3D::Sphere(radius)),
  )
  self.prev_poses.push({ x, y, z, })
  id
}

///|
/// Advance the 3D world by one fixed step, preserving prior poses for interpolation.
pub fn Physics3D::step(self : Physics3D, dt : Double) -> Unit {
  self.prev_poses.clear()
  for b in self.world.bodies {
    self.prev_poses.push({ x: b.x, y: b.y, z: b.z, })
  }
  self.world.step(dt)
}

///|
/// Return interpolated 3D body positions blended by `alpha` in `[0.0, 1.0)`.
pub fn Physics3D::interpolated_poses(
  self : Physics3D,
  alpha : Double,
) -> Array[Pose3D] {
  let out : Array[Pose3D] = []
  for i = 0; i < self.world.bodies.length(); i = i + 1 {
    let b = self.world.bodies[i]
    let curr : Pose3D = { x: b.x, y: b.y, z: b.z, }
    let prev = if i < self.prev_poses.length() {
      self.prev_poses[i]
    } else {
      curr
    }
    out.push(Pose3D::lerp(prev, curr, alpha))
  }
  out
}

///|
/// Cast a 3D ray against all sphere bodies and return the closest hit.
pub fn Physics3D::raycast_sphere(
  self : Physics3D,
  ox : Double,
  oy : Double,
  oz : Double,
  dx : Double,
  dy : Double,
  dz : Double,
) -> RayHit? {
  let mut best : RayHit? = None
  for i = 0; i < self.world.bodies.length(); i = i + 1 {
    let b = self.world.bodies[i]
    match b.shape {
      @spec.Shape3D::Sphere(r) =>
        match @p3d.raycast_sphere(ox, oy, oz, dx, dy, dz, b.x, b.y, b.z, r) {
          Some(t) =>
            match best {
              Some(cur) => if t < cur.t { best = Some({ body_id: i, t, }) }
              None => best = Some({ body_id: i, t, })
            }
          None => ()
        }
      _ => ()
    }
  }
  best
}
