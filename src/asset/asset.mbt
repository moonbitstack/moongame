///|
/// In-memory asset store keyed by path with hot-reload generation tracking.
pub(all) struct AssetServer {
  by_path : Map[String, @spec.AssetHandle]
  bytes_store : Map[Int32, Bytes]
  states : Map[Int32, @spec.AssetState]
  mut next_id : Int32
}

///|
/// Create an empty asset server.
pub fn AssetServer::new() -> AssetServer {
  { by_path: Map([]), bytes_store: Map([]), states: Map([]), next_id: 1, }
}

///|
/// Load or reload raw bytes at `path`, bumping the generation on reload.
pub fn AssetServer::load_bytes(
  self : AssetServer,
  path : String,
  data : Bytes,
) -> @spec.AssetHandle {
  match self.by_path.get(path) {
    Some(existing) => {
      let updated : @spec.AssetHandle = {
        id: existing.id,
        path,
        generation: existing.generation + 1,
      }
      self.by_path[path] = updated
      self.bytes_store[existing.id] = data
      self.states[existing.id] = @spec.AssetState::Loaded
      updated
    }
    None => {
      let id = self.next_id
      self.next_id += 1
      let handle : @spec.AssetHandle = { id, path, generation: 1, }
      self.by_path[path] = handle
      self.bytes_store[id] = data
      self.states[id] = @spec.AssetState::Loaded
      handle
    }
  }
}

///|
/// Replace the bytes of an already known path; `None` when the path is unknown.
pub fn AssetServer::reload(
  self : AssetServer,
  path : String,
  data : Bytes,
) -> @spec.AssetHandle? {
  match self.by_path.get(path) {
    None => None
    Some(_) => Some(self.load_bytes(path, data))
  }
}

///|
/// Return the bytes stored for a handle's id.
pub fn AssetServer::get_bytes(
  self : AssetServer,
  handle : @spec.AssetHandle,
) -> Bytes? {
  self.bytes_store.get(handle.id)
}

///|
/// Return the lifecycle state of a handle, or `Pending` if untracked.
pub fn AssetServer::state(
  self : AssetServer,
  handle : @spec.AssetHandle,
) -> @spec.AssetState {
  match self.states.get(handle.id) {
    Some(s) => s
    None => @spec.AssetState::Pending
  }
}

///|
/// Validate WAV bytes with the audio decoder before storing them.
pub fn AssetServer::load_wav(
  self : AssetServer,
  path : String,
  data : Bytes,
) -> Result[@spec.AssetHandle, String] {
  match @moonaudio.decode_wav(data) {
    Ok(_) => Ok(self.load_bytes(path, data))
    Err(e) => Err(e)
  }
}

///|
/// Validate GLB bytes with the glTF loader before storing them.
pub fn AssetServer::load_glb(
  self : AssetServer,
  path : String,
  data : Bytes,
) -> Result[@spec.AssetHandle, String] {
  let _ = @moongltf.load_glb(data) catch {
    _ => return Err("Invalid GLB asset")
  }
  Ok(self.load_bytes(path, data))
}
