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
/// Return the interpolation factor in `[0.0, 1.0)` between the previous and next fixed steps.
pub fn Time::overstep_alpha(self : Time) -> Double {
  if self.fixed_dt <= 0.0 {
    return 0.0
  }
  let raw = self.accumulator / self.fixed_dt
  if raw < 0.0 {
    0.0
  } else if raw >= 1.0 {
    1.0 - 1.0e-12
  } else {
    raw
  }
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
/// Position, Euler rotation, and scale of a node in 3D space.
#derive(Eq, Debug)
pub(all) struct Transform3D {
  x : Double
  y : Double
  z : Double
  rx : Double
  ry : Double
  rz : Double
  sx : Double
  sy : Double
  sz : Double
}

///|
/// Create an identity 3D transform at the origin with unit scale.
pub fn Transform3D::identity() -> Transform3D {
  {
    x: 0.0,
    y: 0.0,
    z: 0.0,
    rx: 0.0,
    ry: 0.0,
    rz: 0.0,
    sx: 1.0,
    sy: 1.0,
    sz: 1.0,
  }
}

///|
/// Compose a parent global transform with a child local transform.
pub fn Transform3D::compose(
  parent : Transform3D,
  local_t : Transform3D,
) -> Transform3D {
  {
    x: parent.x + local_t.x * parent.sx,
    y: parent.y + local_t.y * parent.sy,
    z: parent.z + local_t.z * parent.sz,
    rx: parent.rx + local_t.rx,
    ry: parent.ry + local_t.ry,
    rz: parent.rz + local_t.rz,
    sx: parent.sx * local_t.sx,
    sy: parent.sy * local_t.sy,
    sz: parent.sz * local_t.sz,
  }
}

///|
/// Linearly interpolate two 3D transforms by `alpha`.
pub fn Transform3D::lerp(
  a : Transform3D,
  b : Transform3D,
  alpha : Double,
) -> Transform3D {
  let inv = 1.0 - alpha
  {
    x: a.x * inv + b.x * alpha,
    y: a.y * inv + b.y * alpha,
    z: a.z * inv + b.z * alpha,
    rx: a.rx * inv + b.rx * alpha,
    ry: a.ry * inv + b.ry * alpha,
    rz: a.rz * inv + b.rz * alpha,
    sx: a.sx * inv + b.sx * alpha,
    sy: a.sy * inv + b.sy * alpha,
    sz: a.sz * inv + b.sz * alpha,
  }
}

///|
/// Propagated world-space transform for a scene entity.
#derive(Eq, Debug)
pub(all) struct GlobalTransform {
  x : Double
  y : Double
  z : Double
  rot : Double
}

///|
/// Create a global transform from 2D coordinates.
pub fn GlobalTransform::from_2d(
  x : Double,
  y : Double,
  rot : Double,
) -> GlobalTransform {
  { x, y, z: 0.0, rot, }
}

///|
/// Categorized runtime error for engine subsystems.
#derive(Eq, Debug)
pub(all) suberror GameError {
  InvalidAsset(path~ : String, reason~ : String)
  StaleHandle(id~ : Int32, expected~ : Int32, actual~ : Int32)
  CycleDetected(node~ : String)
  PluginConflict(name~ : String)
  LimitExceeded(kind~ : String, limit~ : Int32)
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
