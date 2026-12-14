///|
fn main {
  let app = @moongame.default_app(fixed_dt=0.02)
  let root = app.scene.spawn_node("root", 10.0, 5.0)
  let child = app.scene.spawn_node("child", 3.0, -2.0, parent=Some(root))
  let ib = app.add_circle(0.0, 5.0, 1.0, 0.5)
  let steps = app.step(0.05)
  let pos_str = match app.scene.global_position(child) {
    Some((x, y)) => "(" + x.to_string() + "," + y.to_string() + ")"
    None => "none"
  }
  println(
    "plugins=" +
    app.plugins.length().to_string() +
    " steps=" +
    steps.to_string() +
    " ball_y=" +
    app.physics.bodies[ib].y.to_string() +
    " child=" +
    pos_str,
  )
}
