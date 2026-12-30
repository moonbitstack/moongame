// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Resource limits governing queued and resident asset storage.
#derive(Eq, Debug)
pub(all) struct AssetLimits {
  max_assets : Int32
  max_bytes : Int32
  max_queue : Int32
}

///|
/// Sensible default asset limits for interactive games.
pub fn AssetLimits::default() -> AssetLimits {
  { max_assets: 16384, max_bytes: 268435456, max_queue: 256, }
}

///|
/// Open virtual file source contract for decoupled asset loading.
pub(open) trait VfsSource {
  fn read_bytes(Self, String) -> Result[Bytes, String]
  fn exists(Self, String) -> Bool
}

///|
/// In-memory virtual file source for tests, embedded bundles, and web archives.
pub struct MemSource {
  files : Map[String, Bytes]
}

///|
/// Create an empty in-memory asset source.
pub fn MemSource::new() -> MemSource {
  { files: Map([]), }
}

///|
/// Store raw bytes at `path` inside the in-memory source.
pub fn MemSource::put(self : MemSource, path : String, data : Bytes) -> Unit {
  self.files[path] = data
}

///|
/// Read raw bytes from the in-memory map if present.
pub impl VfsSource for MemSource with fn read_bytes(self, path) {
  match self.files.get(path) {
    Some(data) => Ok(data)
    None => Err("asset not found: " + path)
  }
}

///|
/// Return whether `path` is present in the in-memory map.
pub impl VfsSource for MemSource with fn exists(self, path) {
  self.files.contains(path)
}

///|
/// Pending or completed asynchronous load request tracked by `AssetIo`.
#derive(Eq, Debug)
pub(all) struct LoadTicket {
  id : Int32
  path : AssetPath
  state : @spec.AssetState
  error : String?
}

///|
/// Registry mapping file extensions to custom `AssetLoader` implementations.
pub struct AssetLoaderRegistry {
  loaders : Map[String, &AssetLoader]
}

///|
/// Create an empty loader registry.
pub fn AssetLoaderRegistry::new() -> AssetLoaderRegistry {
  { loaders: Map([]), }
}

///|
/// Register a custom loader for every extension it declares.
pub fn AssetLoaderRegistry::register(
  self : AssetLoaderRegistry,
  loader : &AssetLoader,
) -> Unit {
  for ext in loader.extensions() {
    self.loaders[ext] = loader
  }
}

///|
/// Look up the loader registered for a path's file extension.
pub fn AssetLoaderRegistry::find(
  self : AssetLoaderRegistry,
  path : String,
) -> &AssetLoader? {
  let ext = file_ext(path)
  self.loaders.get(ext)
}

///|
/// Extract the lowercased extension after the final `.` in `path`.
fn file_ext(path : String) -> String {
  let chars = path.to_array()
  let mut dot = -1
  for i = chars.length() - 1; i >= 0; i = i - 1 {
    if chars[i] == '.' {
      dot = i
      break
    }
    if chars[i] == '/' || chars[i] == '\\' {
      break
    }
  }
  if dot < 0 || dot + 1 >= chars.length() {
    return ""
  }
  let sb = StringBuilder()
  for i = dot + 1; i < chars.length(); i = i + 1 {
    let c = chars[i]
    let lower = if c >= 'A' && c <= 'Z' {
      (c.to_int() + 32).unsafe_to_char()
    } else {
      c
    }
    sb.write_char(lower)
  }
  sb.to_string()
}

///|
/// Sub-asset entry indexed under a parent path and `#label`.
#derive(Eq, Debug)
pub(all) struct SubAsset {
  full_path : String
  bytes : Bytes
  generation : Int32
}

///|
/// Queued VFS-backed loader supporting sub-asset labels, limits, and reload events.
pub struct AssetIo {
  server : AssetServer
  deps : DepGraph
  limits : AssetLimits
  loaders : AssetLoaderRegistry
  sub_assets : Map[String, SubAsset]
  queue : Array[LoadTicket]
  mut total_bytes : Int32
  mut next_ticket : Int32
}

///|
/// Create an `AssetIo` pipeline wrapping `server` with optional `limits`.
pub fn AssetIo::new(
  server : AssetServer,
  limits~ : AssetLimits = AssetLimits::default(),
) -> AssetIo {
  {
    server,
    deps: DepGraph::new(),
    limits,
    loaders: AssetLoaderRegistry::new(),
    sub_assets: Map([]),
    queue: [],
    total_bytes: 0,
    next_ticket: 1,
  }
}

///|
/// Queue an asset path (including optional `#label` sub-asset) for loading.
pub fn AssetIo::enqueue(
  self : AssetIo,
  raw_path : String,
) -> Result[LoadTicket, String] {
  if self.queue.length() >= self.limits.max_queue {
    return Err("asset load queue limit exceeded")
  }
  let parsed = AssetPath::parse(raw_path)
  let ticket : LoadTicket = {
    id: self.next_ticket,
    path: parsed,
    state: @spec.AssetState::Pending,
    error: None,
  }
  self.next_ticket += 1
  self.queue.push(ticket)
  Ok(ticket)
}

///|
/// Process up to `budget` queued requests against `source`, returning settled tickets.
pub fn AssetIo::poll(
  self : AssetIo,
  source : &VfsSource,
  budget~ : Int32 = 16,
) -> Array[LoadTicket] {
  let done : Array[LoadTicket] = []
  let max_n = if budget < 0 { 0 } else { budget }
  let mut count = 0
  while count < max_n && self.queue.length() > 0 {
    let ticket = self.queue.remove(0)
    count += 1
    if self.server.by_path.length() >= self.limits.max_assets &&
      !self.server.by_path.contains(ticket.path.path) {
      done.push({
        ..ticket,
        state: @spec.AssetState::Failed,
        error: Some("max_assets limit exceeded"),
      })
      continue
    }
    match source.read_bytes(ticket.path.path) {
      Err(err) =>
        done.push({
          ..ticket,
          state: @spec.AssetState::Failed,
          error: Some(err),
        })
      Ok(raw) => {
        let processed = match self.loaders.find(ticket.path.path) {
          Some(loader) => loader.load_asset(ticket.path.path, raw)
          None => Ok(raw)
        }
        match processed {
          Err(err) =>
            done.push({
              ..ticket,
              state: @spec.AssetState::Failed,
              error: Some(err),
            })
          Ok(bytes) => {
            if self.total_bytes + bytes.length() > self.limits.max_bytes {
              done.push({
                ..ticket,
                state: @spec.AssetState::Failed,
                error: Some("max_bytes limit exceeded"),
              })
              continue
            }
            let handle = self.server.load_bytes(ticket.path.path, bytes)
            self.total_bytes += bytes.length()
            match ticket.path.label {
              Some(lbl) => {
                let full = ticket.path.path + "#" + lbl
                self.sub_assets[full] = {
                  full_path: full,
                  bytes,
                  generation: handle.generation,
                }
                self.deps.add_dep(ticket.path.path, full)
              }
              None => ()
            }
            let _ = self.deps.cascade_reload(ticket.path.path)
            done.push({
              ..ticket,
              state: @spec.AssetState::Loaded,
              error: None,
            })
          }
        }
      }
    }
  }
  done
}

///|
/// Register a sub-asset entry under `base_path#label` linked to the parent dependency graph.
pub fn AssetIo::register_sub(
  self : AssetIo,
  base_path : String,
  label : String,
  bytes : Bytes,
) -> SubAsset {
  let full = base_path + "#" + label
  let gen = match self.sub_assets.get(full) {
    Some(prev) => prev.generation + 1
    None => 1
  }
  let entry : SubAsset = { full_path: full, bytes, generation: gen, }
  self.sub_assets[full] = entry
  self.deps.add_dep(base_path, full)
  entry
}

///|
/// Look up a previously loaded sub-asset by canonical `base#label` path.
pub fn AssetIo::get_sub(self : AssetIo, full_path : String) -> SubAsset? {
  self.sub_assets.get(full_path)
}
