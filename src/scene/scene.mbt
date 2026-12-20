///|
/// Entity hierarchy over a component world with cached local and global positions.
pub(all) struct SceneGraph {
  world : @world.World
  c_name : @spec.ComponentId
  c_local : @spec.ComponentId
  c_global : @spec.ComponentId
  entities : Array[@spec.Entity]
  local_pos : Map[Int32, (Double, Double)]
  global_pos : Map[Int32, (Double, Double)]
}

///|
/// Create a scene graph with the components it needs registered on its world.
pub fn SceneGraph::new() -> SceneGraph {
  let world = @world.World::new()
  let c_global = world.register_component("global_pos", default_val="0,0")
  let c_local = world.register_component(
    "local_pos",
    required=[c_global],
    default_val="0,0",
  )
  let c_name = world.register_component("name", default_val="node")
  {
    world,
    c_name,
    c_local,
    c_global,
    entities: [],
    local_pos: Map([]),
    global_pos: Map([]),
  }
}

///|
/// Spawn a named node at a local position, optionally parented to another entity.
pub fn SceneGraph::spawn_node(
  self : SceneGraph,
  name : String,
  x : Double,
  y : Double,
  parent? : @spec.Entity,
) -> @spec.Entity {
  let e = self.world.spawn()
  self.world.insert(e, self.c_name, name)
  self.world.insert(e, self.c_local, x.to_string() + "," + y.to_string())
  self.entities.push(e)
  self.local_pos[e.index] = (x, y)
  self.global_pos[e.index] = (x, y)
  match parent {
    Some(p) => self.world.set_parent(e, p)
    None => ()
  }
  e
}

///|
fn SceneGraph::propagate_node(
  self : SceneGraph,
  e : @spec.Entity,
  px : Double,
  py : Double,
) -> Unit {
  let (lx, ly) = match self.local_pos.get(e.index) {
    Some(v) => v
    None => (0.0, 0.0)
  }
  let gx = px + lx
  let gy = py + ly
  self.global_pos[e.index] = (gx, gy)
  self.world.insert(e, self.c_global, gx.to_string() + "," + gy.to_string())
  for child in self.world.children_of(e) {
    self.propagate_node(child, gx, gy)
  }
}

///|
/// Recompute global positions down every hierarchy from its roots.
pub fn SceneGraph::propagate_transforms(self : SceneGraph) -> Unit {
  for e in self.entities {
    if self.world.is_alive(e) {
      match self.world.parent_of(e) {
        None => self.propagate_node(e, 0.0, 0.0)
        Some(_) => ()
      }
    }
  }
}

///|
/// Return the last propagated global position of an entity.
pub fn SceneGraph::global_position(
  self : SceneGraph,
  e : @spec.Entity,
) -> (Double, Double)? {
  self.global_pos.get(e.index)
}
