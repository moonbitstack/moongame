///|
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
pub fn App::run_startup(self : App) -> Unit {
  if !self.started {
    self.started = true
    for hook in self.registry.on_startup {
      hook()
    }
  }
}

///|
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
#derive(Eq, Debug)
pub(all) struct CorePlugin {
  tag : Int32
}

///|
pub fn CorePlugin::new() -> CorePlugin {
  { tag: 0, }
}

///|
pub impl @spec.Plugin for CorePlugin with fn name(_self) {
  "moongame.core"
}

///|
pub impl @spec.Plugin for CorePlugin with fn register(_self, _reg) {
  ()
}

///|
#derive(Eq, Debug)
pub(all) struct PhysicsPlugin {
  tag : Int32
}

///|
pub fn PhysicsPlugin::new() -> PhysicsPlugin {
  { tag: 0, }
}

///|
pub impl @spec.Plugin for PhysicsPlugin with fn name(_self) {
  "moongame.physics"
}

///|
pub impl @spec.Plugin for PhysicsPlugin with fn register(_self, _reg) {
  ()
}

///|
#derive(Eq, Debug)
pub(all) struct AudioPlugin {
  tag : Int32
}

///|
pub fn AudioPlugin::new() -> AudioPlugin {
  { tag: 0, }
}

///|
pub impl @spec.Plugin for AudioPlugin with fn name(_self) {
  "moongame.audio"
}

///|
pub impl @spec.Plugin for AudioPlugin with fn register(_self, _reg) {
  ()
}

///|
#derive(Eq, Debug)
pub(all) struct NetRollbackPlugin {
  tag : Int32
}

///|
pub fn NetRollbackPlugin::new() -> NetRollbackPlugin {
  { tag: 0, }
}

///|
pub impl @spec.Plugin for NetRollbackPlugin with fn name(_self) {
  "moongame.net_rollback"
}

///|
pub impl @spec.Plugin for NetRollbackPlugin with fn register(_self, _reg) {
  ()
}
