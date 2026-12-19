///|
/// Assembled game application: scene, assets, clock, physics, audio, rollback, and plugins.
pub(all) struct App {
  scene : @scene.SceneGraph
  assets : @asset.AssetServer
  time : @spec.Time
  physics : @p2d.World2D
  mixer : @spatial.Mixer
  rollback : @ggpo.RollbackSession
  plugins : Array[String]
  registry : @spec.PluginRegistry
  mut started : Bool
}

///|
/// Create an empty application with the given fixed timestep.
pub fn App::new(fixed_dt~ : Double = 1.0 / 60.0) -> App {
  {
    scene: @scene.SceneGraph::new(),
    assets: @asset.AssetServer::new(),
    time: @spec.Time::new(fixed_dt~),
    physics: @p2d.World2D::new(),
    mixer: @spatial.Mixer::new(),
    rollback: @ggpo.RollbackSession::new(),
    plugins: [],
    registry: @spec.PluginRegistry::new(),
    started: false,
  }
}

///|
/// Add a dynamic circle body to the application's 2D physics world.
pub fn App::add_circle(
  self : App,
  x : Double,
  y : Double,
  mass : Double,
  r : Double,
) -> Int32 {
  @phys.add_circle(self.physics, x, y, mass, r)
}

///|
/// Register a plugin unless its name is already present; returns whether it was added.
pub fn App::add_plugin(self : App, plugin : &@spec.Plugin) -> Bool {
  let pname = plugin.name()
  for existing in self.plugins {
    if existing == pname {
      return false
    }
  }
  self.plugins.push(pname)
  self.registry.registered.push(pname)
  plugin.register(self.registry)
  true
}

///|
/// Run startup hooks once, guarding against a second call.
pub fn App::run_startup(self : App) -> Unit {
  if !self.started {
    self.started = true
    for hook in self.registry.on_startup {
      hook()
    }
  }
}

///|
/// Advance the application by `dt` seconds, running every stage in order.
pub fn App::step(self : App, dt : Double) -> Int32 {
  self.run_startup()
  let substeps = self.time.advance(dt)
  for _s = 0; _s < substeps; _s = _s + 1 {
    self.physics.step(self.time.fixed_dt)
    for hook in self.registry.on_fixed_update {
      hook(self.time.fixed_dt)
    }
  }
  for hook in self.registry.on_update {
    hook(dt)
  }
  self.scene.propagate_transforms()
  for hook in self.registry.on_render {
    hook()
  }
  let _ = self.scene.world.advance_tick()
  self.scene.world.flush()
  substeps
}

///|
/// Marker plugin that identifies the packed core stage hooks.
#derive(Eq, Debug)
pub(all) struct CorePlugin {
  tag : Int32
}

///|
/// Create the core plugin.
pub fn CorePlugin::new() -> CorePlugin {
  { tag: 0, }
}

///|
/// Declarative `App` configuration resolved via `@moonknob`.
#derive(Eq, Debug)
pub(all) struct AppConfig {
  fixed_dt : Double
  with_core : Bool
  with_physics : Bool
  with_audio : Bool
  with_rollback : Bool
}

///|
/// Default configuration: 60 Hz steps with all four built-in plugins enabled.
pub fn AppConfig::default() -> AppConfig {
  {
    fixed_dt: 1.0 / 60.0,
    with_core: true,
    with_physics: true,
    with_audio: true,
    with_rollback: true,
  }
}

///|
/// Resolve an `AppConfig` from a base record and flat overrides using `@moonknob`.
#callsite(autofill(loc))
pub fn AppConfig::resolve(
  config~ : AppConfig = AppConfig::default(),
  fixed_dt? : Double,
  with_core? : Bool,
  with_physics? : Bool,
  with_audio? : Bool,
  with_rollback? : Bool,
  wins~ : @moonknob.Wins = Extra,
  clash~ : @moonknob.OnClash[AppConfig] = Ignore,
  loc~ : SourceLoc,
) -> AppConfig {
  let names : Array[String] = []
  let pick_b = fn(name : String, base_v : Bool, over : Bool?) -> Bool {
    match over {
      Some(v) => {
        names.push(name)
        match wins {
          Extra => v
          Base => base_v
        }
      }
      None => base_v
    }
  }
  let next_dt = match fixed_dt {
    Some(v) => {
      names.push("fixed_dt")
      match wins {
        Extra => v
        Base => config.fixed_dt
      }
    }
    None => config.fixed_dt
  }
  let merged : AppConfig = {
    fixed_dt: next_dt,
    with_core: pick_b("with_core", config.with_core, with_core),
    with_physics: pick_b("with_physics", config.with_physics, with_physics),
    with_audio: pick_b("with_audio", config.with_audio, with_audio),
    with_rollback: pick_b("with_rollback", config.with_rollback, with_rollback),
  }
  clash.settle(
    config,
    merged,
    names,
    "AppConfig::resolve: config and arguments",
    loc~,
  )
}

///|
/// Build an application from a resolved configuration, adding the selected plugins.
pub fn App::from_config(cfg : AppConfig) -> App {
  let app = App::new(fixed_dt=cfg.fixed_dt)
  if cfg.with_core {
    let _ = app.add_plugin(CorePlugin::new())
  }
  if cfg.with_physics {
    let _ = app.add_plugin(PhysicsPlugin::new())
  }
  if cfg.with_audio {
    let _ = app.add_plugin(AudioPlugin::new())
  }
  if cfg.with_rollback {
    let _ = app.add_plugin(NetRollbackPlugin::new())
  }
  app
}

///|
/// RAII-managed game session implementing `@moonsync.Closable`.
pub struct GameSession {
  app : App
  mut closed : Bool
}

///|
/// Open a session and run the startup stage of its application.
pub fn GameSession::open(
  cfg~ : AppConfig = AppConfig::default(),
) -> GameSession {
  let app = App::from_config(cfg)
  app.run_startup()
  { app, closed: false, }
}

///|
/// Whether the session has been closed.
pub fn GameSession::is_closed(self : GameSession) -> Bool {
  self.closed
}

///|
/// Closing a session flushes its scene world and is idempotent.
pub impl @moonsync.Closable for GameSession with fn close_sync(self) {
  if !self.closed {
    self.closed = true
    self.app.scene.world.flush()
  }
}

///|
/// The core plugin registers no hooks of its own.
pub impl @spec.Plugin for CorePlugin with fn name(_self) {
  "moongame.core"
}

///|
pub impl @spec.Plugin for CorePlugin with fn register(_self, _reg) {
  ()
}

///|
/// Marker plugin that owns the physics subsystem slot.
#derive(Eq, Debug)
pub(all) struct PhysicsPlugin {
  tag : Int32
}

///|
/// Create the physics plugin.
pub fn PhysicsPlugin::new() -> PhysicsPlugin {
  { tag: 0, }
}

///|
/// The physics plugin registers no hooks of its own.
pub impl @spec.Plugin for PhysicsPlugin with fn name(_self) {
  "moongame.physics"
}

///|
pub impl @spec.Plugin for PhysicsPlugin with fn register(_self, _reg) {
  ()
}

///|
/// Marker plugin that owns the audio mixer slot.
#derive(Eq, Debug)
pub(all) struct AudioPlugin {
  tag : Int32
}

///|
/// Create the audio plugin.
pub fn AudioPlugin::new() -> AudioPlugin {
  { tag: 0, }
}

///|
/// The audio plugin registers no hooks of its own.
pub impl @spec.Plugin for AudioPlugin with fn name(_self) {
  "moongame.audio"
}

///|
pub impl @spec.Plugin for AudioPlugin with fn register(_self, _reg) {
  ()
}

///|
/// Marker plugin that owns the rollback network slot.
#derive(Eq, Debug)
pub(all) struct NetRollbackPlugin {
  tag : Int32
}

///|
/// Create the netcode rollback plugin.
pub fn NetRollbackPlugin::new() -> NetRollbackPlugin {
  { tag: 0, }
}

///|
/// The rollback plugin registers no hooks of its own.
pub impl @spec.Plugin for NetRollbackPlugin with fn name(_self) {
  "moongame.net_rollback"
}

///|
pub impl @spec.Plugin for NetRollbackPlugin with fn register(_self, _reg) {
  ()
}
