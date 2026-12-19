///|
test "asset server assigns ids and bumps generation on each load" {
  let server = @asset.AssetServer::new()
  let h1 = server.load_bytes("hero.glb", b"first")
  assert_eq(h1.id, 1)
  assert_eq(h1.path, "hero.glb")
  assert_eq(h1.generation, 1)
  assert_eq(server.state(h1), @spec.AssetState::Loaded)
  assert_true(server.get_bytes(h1) is Some(_))

  let h2 = server.load_bytes("hero.glb", b"second")
  assert_eq(h2.id, h1.id)
  assert_eq(h2.generation, 2)
  assert_eq(server.state(h2), @spec.AssetState::Loaded)
  assert_eq(server.state(h1), @spec.AssetState::Loaded)
  assert_true(server.get_bytes(h1) is Some(_))

  let other = server.load_bytes("tile.glb", b"third")
  assert_eq(other.id, 2)
  assert_eq(other.generation, 1)
}

///|
test "asset server reload reports unknown paths and keeps handles valid" {
  let server = @asset.AssetServer::new()
  assert_true(server.reload("missing.glb", b"x") is None)

  let h1 = server.load_bytes("fx.wav", b"one")
  match server.reload("fx.wav", b"two") {
    Some(h2) => {
      assert_eq(h2.id, h1.id)
      assert_eq(h2.generation, 2)
      assert_eq(server.state(h2), @spec.AssetState::Loaded)
      assert_true(server.get_bytes(h2) is Some(_))
    }
    None => assert_true(false)
  }
  let unknown : @spec.AssetHandle = { id: 99, path: "x", generation: 1, }
  assert_true(server.get_bytes(unknown) is None)
  assert_eq(server.state(unknown), @spec.AssetState::Pending)
}

///|
test "asset server validates wav bytes before storing them" {
  let server = @asset.AssetServer::new()
  let wav = @moonaudio.encode_wav({
    format: { sample_rate: 48000, channels: 1, },
    samples: [0.0, 0.5, -0.5],
  })
  match server.load_wav("sfx/hit.wav", wav) {
    Ok(h) => {
      assert_eq(h.generation, 1)
      assert_eq(server.state(h), @spec.AssetState::Loaded)
      assert_true(server.get_bytes(h) is Some(_))
    }
    Err(_) => assert_true(false)
  }
  match server.load_wav("sfx/bad.wav", b"not a wave file") {
    Ok(_) => assert_true(false)
    Err(_) => ()
  }
  assert_true(server.reload("sfx/bad.wav", b"still bad") is None)
}

///|
test "asset server validates glb bytes before storing them" {
  let server = @asset.AssetServer::new()
  let glb = @moongltf.sample_triangle_glb()
  match server.load_glb("models/tri.glb", glb) {
    Ok(h) => {
      assert_eq(h.generation, 1)
      assert_eq(server.state(h), @spec.AssetState::Loaded)
      assert_true(server.get_bytes(h) is Some(_))
    }
    Err(_) => assert_true(false)
  }
  match server.load_glb("models/bad.glb", b"glTF-but-not-really") {
    Ok(_) => assert_true(false)
    Err(message) => assert_eq(message, "Invalid GLB asset")
  }
  assert_true(server.reload("models/bad.glb", b"x") is None)
}
