///|
/// Stages of a frame in execution order, from startup to render.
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
/// Numeric position of the stage inside a frame; larger runs later.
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
/// Identity of a loaded asset: stable id, path, and reload generation.
#derive(Eq, Debug)
pub(all) struct AssetHandle {
  id : Int32
  path : String
  generation : Int32
}

///|
/// Lifecycle of an asset tracked by an asset server.
#derive(Eq, Debug)
pub(all) enum AssetState {
  Pending
  Loaded
  Failed
}

///|
/// Frame and fixed-step clock with a leftover accumulator.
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
/// Create a clock with the given fixed timestep in seconds.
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
/// Advance the clock by `dt` seconds and return how many fixed steps are due.
pub fn Time::advance(self : Time, dt : Double) -> Int32 {
  self.dt = dt
  self.elapsed += dt
  self.frame += 1
  self.accumulator += dt
  let mut steps = 0
  while self.accumulator >= self.fixed_dt - 1.0e-12 {
    self.accumulator -= self.fixed_dt
    if self.accumulator < 0.0 {
      self.accumulator = 0.0
    }
    steps += 1
    self.fixed_steps += 1
  }
  steps
}

///|
/// Position and rotation of a node on the 2D plane.
#derive(Eq, Debug)
pub(all) struct Transform2D {
  x : Double
  y : Double
  rot : Double
}

///|
/// Hooks contributed by plugins for each stage of the application loop.
pub(all) struct PluginRegistry {
  registered : Array[String]
  on_startup : Array[() -> Unit]
  on_fixed_update : Array[(Double) -> Unit]
  on_update : Array[(Double) -> Unit]
  on_render : Array[() -> Unit]
}

///|
/// Create an empty registry with no hooks.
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
/// Register a hook that runs once before the first frame.
pub fn PluginRegistry::add_startup(
  self : PluginRegistry,
  f : () -> Unit,
) -> Unit {
  self.on_startup.push(f)
}

///|
/// Register a hook that runs once per fixed simulation step.
pub fn PluginRegistry::add_fixed_update(
  self : PluginRegistry,
  f : (Double) -> Unit,
) -> Unit {
  self.on_fixed_update.push(f)
}

///|
/// Register a hook that runs once per rendered frame.
pub fn PluginRegistry::add_update(
  self : PluginRegistry,
  f : (Double) -> Unit,
) -> Unit {
  self.on_update.push(f)
}

///|
/// Register a hook that runs after transforms are propagated each frame.
pub fn PluginRegistry::add_render(
  self : PluginRegistry,
  f : () -> Unit,
) -> Unit {
  self.on_render.push(f)
}

///|
/// Extension point that contributes hooks under a unique name.
pub(open) trait Plugin {
  fn name(Self) -> String
  fn register(Self, PluginRegistry) -> Unit
}
