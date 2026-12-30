// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
struct UpperLoader {}

///|
impl @asset.AssetLoader for UpperLoader with fn extensions(_self) {
  ["bin", "dat"]
}

///|
impl @asset.AssetLoader for UpperLoader with fn load_asset(_self, _path, data) {
  if data.length() == 0 {
    Err("empty payload")
  } else {
    Ok(data)
  }
}

///|
test "asset io loads via vfs source and tracks sub-asset labels" {
  let server = @asset.AssetServer::new()
  let io = @asset.AssetIo::new(server)
  let mem = @asset.MemSource::new()
  mem.put("scene.glb", b"\x01\x02\x03")
  let t1 = io.enqueue("scene.glb#Mesh0")
  match t1 {
    Ok(ticket) => {
      assert_eq(ticket.path.path, "scene.glb")
      assert_eq(ticket.path.label, Some("Mesh0"))
    }
    Err(_) => assert_true(false)
  }
  let done = io.poll(mem, budget=4)
  assert_eq(done.length(), 1)
  assert_eq(done[0].state, @spec.AssetState::Loaded)
  assert_true(io.get_sub("scene.glb#Mesh0") is Some(_))
  let _ = io.register_sub("scene.glb", "Material1", b"\x09")
  let affected = io.deps.cascade_reload("scene.glb")
  assert_true(affected.length() >= 3)
}

///|
test "asset io invokes custom loader and enforces limits" {
  let server = @asset.AssetServer::new()
  let limits : @asset.AssetLimits = {
    max_assets: 1,
    max_bytes: 16,
    max_queue: 2,
  }
  let io = @asset.AssetIo::new(server, limits~)
  io.loaders.register(UpperLoader::{ })
  let mem = @asset.MemSource::new()
  mem.put("ok.bin", b"abc")
  mem.put("empty.bin", b"")
  let _ = io.enqueue("empty.bin")
  let _ = io.enqueue("ok.bin")
  assert_true(io.enqueue("extra.bin") is Err(_))
  let done = io.poll(mem)
  assert_eq(done.length(), 2)
  assert_eq(done[0].state, @spec.AssetState::Failed)
  assert_eq(done[1].state, @spec.AssetState::Loaded)
}
