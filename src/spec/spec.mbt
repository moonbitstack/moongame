///|
#derive(Eq, Debug)
pub(all) enum Stage {
  Startup
  PreUpdate
  FixedUpdate
  Update
  PostUpdate
  Render
}

///|
pub fn Stage::order(self : Stage) -> Int32 {
  match self {
    Startup => 0
    PreUpdate => 1
    FixedUpdate => 2
    Update => 3
    PostUpdate => 4
    Render => 5
  }
}

///|
#derive(Eq, Debug)
pub(all) struct AssetHandle {
  id : Int32
  path : String
  generation : Int32
}

///|
#derive(Eq, Debug)
pub(all) enum AssetState {
  Pending
  Loaded
  Failed
}

///|
#derive(Eq, Debug)
pub(all) struct Time {
  mut dt : Double
  mut elapsed : Double
  fixed_dt : Double
  mut accumulator : Double
  mut frame : Int32
  mut fixed_steps : Int32
}

///|
pub fn Time::new(fixed_dt~ : Double = 1.0 / 60.0) -> Time {
  {
    dt: 0.0,
    elapsed: 0.0,
    fixed_dt,
    accumulator: 0.0,
    frame: 0,
    fixed_steps: 0,
  }
}

///|
pub fn Time::advance(self : Time, dt : Double) -> Int32 {
  self.dt = dt
  self.elapsed += dt
  self.frame += 1
  self.accumulator += dt
  let mut steps = 0
  while self.accumulator >= self.fixed_dt - 1.0e-12 {
    self.accumulator -= self.fixed_dt
    if self.accumulator < 0.0 {
      self.accumulator -= self.fixed_dt
    }
    steps += 1
    self.fixed_steps += 1
  }
  steps
}

///|
#derive(Eq, Debug)
pub(all) struct Transform2D {
  x : Double
  y : Double
  rot : Double
}

///|
pub(all) struct PluginRegistry {
  registered : Array[String]
  on_startup : Array[() -> Unit]
  on_fixed_update : Array[(Double) -> Unit]
  on_update : Array[(Double) -> Unit]
  on_render : Array[() -> Unit]
}

///|
pub fn PluginRegistry::new() -> PluginRegistry {
  {
    registered: [],
    on_startup: [],
    on_fixed_update: [],
    on_update: [],
    on_render: [],
  }
}

///|
pub fn PluginRegistry::add_startup(
  self : PluginRegistry,
  f : () -> Unit,
) -> Unit {
  self.on_startup.push(f)
}

///|
pub fn PluginRegistry::add_fixed_update(
  self : PluginRegistry,
  f : (Double) -> Unit,
) -> Unit {
  self.on_fixed_update.push(f)
}

///|
pub fn PluginRegistry::add_update(
  self : PluginRegistry,
  f : (Double) -> Unit,
) -> Unit {
  self.on_update.push(f)
}

///|
pub fn PluginRegistry::add_render(
  self : PluginRegistry,
  f : () -> Unit,
) -> Unit {
  self.on_render.push(f)
}

///|
pub(open) trait Plugin {
  fn name(Self) -> String
  fn register(Self, PluginRegistry) -> Unit
}
