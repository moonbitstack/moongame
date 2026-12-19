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
