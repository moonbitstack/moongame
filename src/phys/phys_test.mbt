// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "add_circle appends a dynamic body and returns its index" {
  let w = @p2d.World2D::new()
  let first = @phys.add_circle(w, 1.0, 2.0, 2.0, 0.5)
  let second = @phys.add_circle(w, -1.0, 4.0, 4.0, 0.25)
  assert_eq(first, 0)
  assert_eq(second, 1)
  assert_eq(w.bodies.length(), 2)
  assert_eq(w.bodies[first].x, 1.0)
  assert_eq(w.bodies[first].y, 2.0)
  assert_eq(w.bodies[second].x, -1.0)
  match w.bodies[first].shape {
    @spec.Shape2D::Circle(r) => assert_eq(r, 0.5)
    _ => assert_true(false)
  }
  assert_eq(w.bodies[first].kind, @spec.BodyKind::Dynamic)
}

///|
test "p2d world integrates gravity and resolves circle contact" {
  let falling = @p2d.World2D::new()
  let id = @phys.add_circle(falling, 0.0, 10.0, 1.0, 0.5)
  falling.step(0.1)
  assert_true(falling.bodies[id].vy < 0.0)
  assert_true(falling.bodies[id].y < 10.0)

  let zero_g = @p2d.World2D::new(gx=0.0, gy=0.0)
  let left = zero_g.add_body(
    @p2d.Body2D::dynamic(0.0, 0.0, 1.0, @spec.Shape2D::Circle(1.0)),
  )
  let right = zero_g.add_body(
    @p2d.Body2D::dynamic(1.5, 0.0, 1.0, @spec.Shape2D::Circle(1.0)),
  )
  zero_g.bodies[left].vx = 1.0
  zero_g.bodies[right].vx = -1.0
  zero_g.step(0.01)
  let vx_left = zero_g.bodies[left].vx
  let vx_right = zero_g.bodies[right].vx
  assert_true(vx_left <= 0.0)
  assert_true(vx_right >= 0.0)
  assert_eq(vx_left + vx_right, 0.0)
}

///|
test "Physics2D interpolates poses, casts rays, and snapshots deterministically" {
  let sim = @phys.Physics2D::new(gx=0.0, gy=-10.0)
  let id = sim.add_circle(0.0, 5.0, 1.0, 1.0)
  let snap = sim.snapshot()
  let h0 = sim.state_hash()
  sim.step(0.1)
  let mid = sim.interpolated_poses(0.5)[id]
  assert_true(mid.y < 5.0 && mid.y > sim.world.bodies[id].y)
  match sim.raycast_circle(-5.0, sim.world.bodies[id].y, 1.0, 0.0) {
    Some(hit) => assert_eq(hit.body_id, id)
    None => assert_true(false)
  }
  sim.restore(snap)
  assert_eq(sim.state_hash(), h0)
}

///|
test "Physics3D steps spheres and casts rays" {
  let sim = @phys.Physics3D::new(gx=0.0, gy=-10.0, gz=0.0)
  let id = sim.add_sphere(0.0, 10.0, 0.0, 1.0, 1.0)
  sim.step(0.1)
  let poses = sim.interpolated_poses(0.5)
  assert_true(poses[id].y < 10.0)
  match sim.raycast_sphere(-5.0, sim.world.bodies[id].y, 0.0, 1.0, 0.0, 0.0) {
    Some(hit) => assert_eq(hit.body_id, id)
    None => assert_true(false)
  }
}
