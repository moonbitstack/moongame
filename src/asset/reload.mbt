// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Parsed asset path supporting optional sub-asset labels (`scene.glb#Mesh0`).
#derive(Eq, Debug)
pub(all) struct AssetPath {
  path : String
  label : String?
}

///|
/// Parse an asset path string into base path and optional `#label` fragment.
pub fn AssetPath::parse(raw : String) -> AssetPath {
  let chars = raw.to_array()
  let mut split = -1
  for i = 0; i < chars.length(); i = i + 1 {
    if chars[i] == '#' {
      split = i
      break
    }
  }
  if split < 0 {
    return { path: raw, label: None, }
  }
  let base = StringBuilder()
  let frag = StringBuilder()
  for i = 0; i < split; i = i + 1 {
    base.write_char(chars[i])
  }
  for i = split + 1; i < chars.length(); i = i + 1 {
    frag.write_char(chars[i])
  }
  let lbl = frag.to_string()
  if lbl.length() == 0 {
    { path: base.to_string(), label: None, }
  } else {
    { path: base.to_string(), label: Some(lbl), }
  }
}

///|
/// Format the asset path back into canonical string form.
pub fn AssetPath::to_string(self : AssetPath) -> String {
  match self.label {
    Some(lbl) => self.path + "#" + lbl
    None => self.path
  }
}

///|
/// Strongly typed generational handle preventing ABA reuse after removal.
#derive(Eq, Debug)
pub(all) struct Handle[A] {
  slot : Int32
  generation : Int32
  _marker : A?
}

///|
/// Create a typed handle referencing `slot` at `generation`.
pub fn[A] Handle::new(slot : Int32, generation : Int32) -> Handle[A] {
  { slot, generation, _marker: None, }
}

///|
/// Lifecycle event emitted by `Assets[A]` and hot-reload propagation.
#derive(Eq, Debug)
pub(all) enum AssetEvent {
  Created(path~ : String, generation~ : Int32)
  Modified(path~ : String, generation~ : Int32)
  Removed(path~ : String)
}

///|
/// Open loader contract for custom user asset formats.
pub(open) trait AssetLoader {
  fn extensions(Self) -> Array[String]
  fn load_asset(Self, String, Bytes) -> Result[Bytes, String]
}

///|
/// Generational slot storage for typed assets with ABA-safe removal.
pub struct Assets[A] {
  slots : Array[A?]
  generations : Array[Int32]
  free_list : Array[Int32]
}

///|
/// Create an empty generational asset store.
pub fn[A] Assets::new() -> Assets[A] {
  { slots: [], generations: [], free_list: [], }
}

///|
/// Insert an asset value and return its generational handle.
pub fn[A] Assets::insert(self : Assets[A], value : A) -> Handle[A] {
  match self.free_list.pop() {
    Some(slot) => {
      self.slots[slot] = Some(value)
      Handle::new(slot, self.generations[slot])
    }
    None => {
      let slot = self.slots.length()
      self.slots.push(Some(value))
      self.generations.push(1)
      Handle::new(slot, 1)
    }
  }
}

///|
/// Retrieve the asset if the handle slot is occupied and its generation matches.
pub fn[A] Assets::get(self : Assets[A], handle : Handle[A]) -> A? {
  if handle.slot < 0 || handle.slot >= self.slots.length() {
    return None
  }
  if self.generations[handle.slot] != handle.generation {
    return None
  }
  self.slots[handle.slot]
}

///|
/// Replace an asset in place and bump its generation, returning the new handle.
pub fn[A] Assets::replace(
  self : Assets[A],
  handle : Handle[A],
  value : A,
) -> Handle[A]? {
  if handle.slot < 0 || handle.slot >= self.slots.length() {
    return None
  }
  if self.generations[handle.slot] != handle.generation {
    return None
  }
  let next_gen = self.generations[handle.slot] + 1
  self.generations[handle.slot] = next_gen
  self.slots[handle.slot] = Some(value)
  Some(Handle::new(handle.slot, next_gen))
}

///|
/// Remove an asset by handle, bumping the slot generation so stale handles fail.
pub fn[A] Assets::remove(self : Assets[A], handle : Handle[A]) -> Bool {
  if handle.slot < 0 || handle.slot >= self.slots.length() {
    return false
  }
  if self.generations[handle.slot] != handle.generation {
    return false
  }
  match self.slots[handle.slot] {
    Some(_) => {
      self.slots[handle.slot] = None
      self.generations[handle.slot] += 1
      self.free_list.push(handle.slot)
      true
    }
    None => false
  }
}

///|
/// Return whether the handle still resolves to a live asset.
pub fn[A] Assets::contains(self : Assets[A], handle : Handle[A]) -> Bool {
  match self.get(handle) {
    Some(_) => true
    None => false
  }
}

///|
/// Dependency graph tracking cascading hot-reload propagation with cycle guard.
pub struct DepGraph {
  dependents : Map[String, Array[String]]
  generations : Map[String, Int32]
  events : Array[AssetEvent]
}

///|
/// Create an empty asset dependency graph.
pub fn DepGraph::new() -> DepGraph {
  { dependents: Map([]), generations: Map([]), events: [], }
}

///|
/// Record that `dependent` relies on `source` (e.g. material depends on texture).
pub fn DepGraph::add_dep(
  self : DepGraph,
  source : String,
  dependent : String,
) -> Unit {
  if source == dependent {
    return
  }
  match self.dependents.get(source) {
    Some(list) => {
      for item in list {
        if item == dependent {
          return
        }
      }
      list.push(dependent)
    }
    None => self.dependents[source] = [dependent]
  }
}

///|
/// Reload `root` and cascade generation bumps to every transitive dependent once.
pub fn DepGraph::cascade_reload(
  self : DepGraph,
  root : String,
  max_depth~ : Int32 = 32,
) -> Array[String] {
  let visited : Map[String, Bool] = Map([])
  let queue : Array[(String, Int32)] = [(root, 0)]
  let affected : Array[String] = []
  let mut head = 0
  while head < queue.length() {
    let (node, depth) = queue[head]
    head += 1
    if depth > max_depth {
      continue
    }
    if visited.contains(node) {
      continue
    }
    visited[node] = true
    let next_gen = match self.generations.get(node) {
      Some(g) => g + 1
      None => 1
    }
    self.generations[node] = next_gen
    affected.push(node)
    self.events.push(AssetEvent::Modified(path=node, generation=next_gen))
    match self.dependents.get(node) {
      Some(list) =>
        for child in list {
          if !visited.contains(child) {
            queue.push((child, depth + 1))
          }
        }
      None => ()
    }
  }
  affected
}

///|
/// Return the latest reload generation tracked for `path`, or zero if unseen.
pub fn DepGraph::generation(self : DepGraph, path : String) -> Int32 {
  match self.generations.get(path) {
    Some(g) => g
    None => 0
  }
}

///|
/// Drain and return all queued asset events in emission order.
pub fn DepGraph::drain_events(self : DepGraph) -> Array[AssetEvent] {
  let out = self.events.copy()
  self.events.clear()
  out
}
