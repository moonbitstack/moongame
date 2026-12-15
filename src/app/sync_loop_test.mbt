///|
test "App::step_parallel deterministic energy and FramePipeline lifecycle" {
  let app = @app.App::new(fixed_dt=1.0 / 60.0)
  ignore(app.add_circle(0.0, 10.0, 2.0, 0.5))
  ignore(app.add_circle(1.0, 10.0, 3.0, 0.5))
  let steps = app.step_parallel(1.0 / 60.0, schedule=@par.ParSchedule::Guided)
  assert_eq(steps, 1)
  let e1 = app.kinetic_energy_det(workers=1)
  let e4 = app.kinetic_energy_det(workers=4)
  assert_eq(e1, e4)
  assert_true(e4 > 0.0)

  let pipe = try! @app.FramePipeline::new(audio_cap=16, net_cap=8)
  assert_true(pipe.push_command("spawn"))
  assert_true(pipe.push_command("step"))
  assert_eq(pipe.drain_commands(max=8), ["spawn", "step"])
  assert_eq(pipe.audio().capacity(), 16)
  ignore(pipe.transport())
  let child = pipe.token().child()
  @moonsync.Closable::close_sync(pipe)
  assert_true(child.is_cancelled())
  assert_false(pipe.push_command("after-close"))
}
