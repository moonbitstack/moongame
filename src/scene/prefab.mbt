// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Declarative node entry inside a `Prefab` with key-value properties.
#derive(Eq, Debug)
pub(all) struct PrefabNode {
  name : String
  parent : String?
  x : Double
  y : Double
  props : Map[String, String]
}

///|
/// Reusable declarative scene template supporting versioned schema migration.
#derive(Eq, Debug)
pub(all) struct Prefab {
  name : String
  version : Int32
  nodes : Array[PrefabNode]
}

///|
/// Create an empty prefab at the specified schema version.
pub fn Prefab::new(name : String, version~ : Int32 = 1) -> Prefab {
  { name, version, nodes: [], }
}

///|
/// Append a node entry to the prefab definition.
pub fn Prefab::add_node(
  self : Prefab,
  name : String,
  x : Double,
  y : Double,
  parent? : String,
  props~ : Map[String, String] = Map([]),
) -> Unit {
  self.nodes.push({ name, parent, x, y, props, })
}

///|
/// Apply instance-level property overrides onto a named prefab node without losing defaults.
pub fn Prefab::apply_overrides(
  self : Prefab,
  node_name : String,
  overrides : Map[String, String],
) -> Prefab {
  let next_nodes : Array[PrefabNode] = []
  for node in self.nodes {
    if node.name == node_name {
      let merged : Map[String, String] = Map([])
      for k, v in node.props {
        merged[k] = v
      }
      for k, v in overrides {
        merged[k] = v
      }
      next_nodes.push({
        name: node.name,
        parent: node.parent,
        x: node.x,
        y: node.y,
        props: merged,
      })
    } else {
      next_nodes.push(node)
    }
  }
  { name: self.name, version: self.version, nodes: next_nodes, }
}

///|
/// Instantiate every prefab node into a `SceneGraph`, wiring parent relations.
pub fn Prefab::spawn_into(
  self : Prefab,
  graph : SceneGraph,
) -> Array[@spec.Entity] {
  let by_name : Map[String, @spec.Entity] = Map([])
  let spawned : Array[@spec.Entity] = []
  for node in self.nodes {
    let parent_ent = match node.parent {
      Some(pname) => by_name.get(pname)
      None => None
    }
    let ent = match parent_ent {
      Some(p) => graph.spawn_node(node.name, node.x, node.y, parent=p)
      None => graph.spawn_node(node.name, node.x, node.y)
    }
    by_name[node.name] = ent
    spawned.push(ent)
  }
  spawned
}

///|
/// Open schema migration step upgrading a `Prefab` from one version to the next.
pub(open) trait SceneMigrator {
  fn from_version(Self) -> Int32
  fn to_version(Self) -> Int32
  fn migrate(Self, Prefab) -> Prefab
}

///|
/// Run a chain of migrators in sequence when versions match.
pub fn migrate_prefab(prefab : Prefab, steps : Array[&SceneMigrator]) -> Prefab {
  let mut cur = prefab
  for step in steps {
    if cur.version == step.from_version() {
      cur = step.migrate(cur)
    }
  }
  cur
}
