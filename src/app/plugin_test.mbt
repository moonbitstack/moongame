///|
struct ProbePlugin {
  log : Array[String]
}

///|
impl @spec.Plugin for ProbePlugin with fn name(_self) {
  "user.probe"
}

///|
impl @spec.Plugin for ProbePlugin with fn register(self, reg) {
  reg.add_startup(fn() { self.log.push("startup") })
  reg.add_fixed_update(fn(_dt) { self.log.push("fixed") })
  reg.add_update(fn(_dt) { self.log.push("update") })
  reg.add_render(fn() { self.log.push("render") })
}

///|
test "AppConfig resolve precedence and base wins" {
  let base = @app.AppConfig::resolve(with_audio=false, fixed_dt=0.01)
  assert_eq(base.with_audio, false)
  assert_eq(base.fixed_dt, 0.01)
  assert_eq(base.with_core, true)

  let overridden = @app.AppConfig::resolve(config=base, with_audio=true)
  assert_eq(overridden.with_audio, true)
  assert_eq(overridden.fixed_dt, 0.01)

  let kept = @app.AppConfig::resolve(config=base, with_audio=true, wins=Base)
  assert_eq(kept.with_audio, false)
  assert_eq(kept.fixed_dt, 0.01)
}

///|
test "AppConfig resolve keeps every field from an explicit config" {
  let custom : @app.AppConfig = {
    fixed_dt: 0.005,
    with_core: false,
    with_physics: true,
    with_audio: false,
    with_rollback: true,
  }
  let resolved = @app.AppConfig::resolve(config=custom, wins=Base)
  assert_eq(resolved, custom)
  let ignored = @app.AppConfig::resolve(
    config=custom,
    with_physics=false,
    clash=Ignore,
  )
  assert_eq(ignored.with_physics, false)
}

///|
test "App from_config adds exactly the selected plugins" {
  let none = @app.App::from_config({
    fixed_dt: 1.0 / 60.0,
    with_core: false,
    with_physics: false,
    with_audio: false,
    with_rollback: false,
  })
  assert_eq(none.plugins.length(), 0)

  let only_physics = @app.AppConfig::resolve(
    with_core=false,
    with_audio=false,
    with_rollback=false,
  )
  let app = @app.App::from_config(only_physics)
  assert_eq(app.plugins, ["moongame.physics"])
  assert_eq(app.step(1.0 / 60.0), 1)
}

///|
test "App runs startup hooks once and preserves registration order" {
  let app = @app.App::new(fixed_dt=0.02)
  let log : Array[String] = []
  let probe : ProbePlugin = { log, }
  assert_true(app.add_plugin(probe))
  assert_false(app.add_plugin(probe))
  assert_eq(app.plugins, ["user.probe"])

  assert_eq(app.step(0.02), 1)
  assert_true(app.started)
  assert_eq(log, ["startup", "fixed", "update", "render"])

  log.clear()
  assert_eq(app.step(0.04), 2)
  assert_eq(log, ["fixed", "fixed", "update", "render"])
  app.run_startup()
  assert_eq(log, ["fixed", "fixed", "update", "render"])
}

///|
test "GameSession opens once and close is idempotent" {
  let session = @app.GameSession::open(cfg={
    fixed_dt: 1.0 / 60.0,
    with_core: true,
    with_physics: false,
    with_audio: false,
    with_rollback: false,
  })
  assert_false(session.is_closed())
  assert_true(session.app.started)
  assert_eq(session.app.plugins, ["moongame.core"])
  @moonsync.Closable::close_sync(session)
  assert_true(session.is_closed())
  @moonsync.Closable::close_sync(session)
  assert_true(session.is_closed())
}

///|
test "FramePipeline default capacities and closed state" {
  ignore(@app.App::new(fixed_dt=1.0 / 60.0).step(0.0))
  let pipe = try! @app.FramePipeline::new()
  assert_eq(pipe.audio().capacity(), 1024)
  let root = pipe.token()
  assert_false(root.is_cancelled())
  let child = root.child()
  assert_true(pipe.push_command("tick"))
  assert_eq(pipe.drain_commands(max=4), ["tick"])
  assert_eq(pipe.drain_commands(max=4), [])
  @moonsync.Closable::close_sync(pipe)
  assert_true(root.is_cancelled())
  assert_true(child.is_cancelled())
  assert_false(pipe.push_command("late"))
}
