///|
pub fn new_app(fixed_dt~ : Double = 1.0 / 60.0) -> @app.App {
  @app.App::new(fixed_dt~)
}

///|
pub fn default_app(fixed_dt~ : Double = 1.0 / 60.0) -> @app.App {
  let a = @app.App::new(fixed_dt~)
  let _ = a.add_plugin(@app.CorePlugin::new())
  let _ = a.add_plugin(@app.PhysicsPlugin::new())
  let _ = a.add_plugin(@app.AudioPlugin::new())
  let _ = a.add_plugin(@app.NetRollbackPlugin::new())
  a
}
