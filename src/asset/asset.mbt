///|
pub(all) struct AssetServer {
  by_path : Map[String, @spec.AssetHandle]
  bytes_store : Map[Int32, Bytes]
  states : Map[Int32, @spec.AssetState]
  mut next_id : Int32
}

///|
pub fn AssetServer::new() -> AssetServer {
  { by_path: Map([]), bytes_store: Map([]), states: Map([]), next_id: 1, }
}

///|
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
pub fn AssetServer::get_bytes(
  self : AssetServer,
  handle : @spec.AssetHandle,
) -> Bytes? {
  self.bytes_store.get(handle.id)
}

///|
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
