///|
priv struct CustomCounterPlugin {
  log : Array[String]
}

///|
impl @spec.Plugin for CustomCounterPlugin with fn name(_self) {
  "user.custom_counter"
}

///|
impl @spec.Plugin for CustomCounterPlugin with fn register(self, reg) {
  reg.add_startup(fn() { self.log.push("startup") })
  reg.add_fixed_update(fn(_dt) { self.log.push("fixed") })
  reg.add_update(fn(_dt) { self.log.push("update") })
  reg.add_render(fn() { self.log.push("render") })
}

///|
test "app plugin deduplication and stage execution order" {
  let app = @moongame.default_app(fixed_dt=0.02)
  let log : Array[String] = []
  let custom : CustomCounterPlugin = { log, }
  assert_true(app.add_plugin(custom))
  assert_false(app.add_plugin(custom))
  assert_eq(app.plugins.length(), 5)

  let steps1 = app.step(0.05)
  assert_eq(steps1, 2)
  assert_eq(log, ["startup", "fixed", "fixed", "update", "render"])

  let steps2 = app.step(0.05)
  assert_eq(steps2, 3)
  assert_true(app.time.accumulator.abs() < 1.0e-9)
}

///|
test "scene graph propagates moonecs ChildOf transforms" {
  let app = @moongame.new_app()
  let parent = app.scene.spawn_node("root", 10.0, 5.0)
  let child = app.scene.spawn_node("child", 3.0, -2.0, parent=Some(parent))
  let grand = app.scene.spawn_node("grand", 1.0, 4.0, parent=Some(child))
  let _ = app.step(1.0 / 60.0)

  match app.scene.global_position(child) {
    Some((x, y)) => {
      assert_true((x - 13.0).abs() < 1.0e-9)
      assert_true((y - 3.0).abs() < 1.0e-9)
    }
    None => assert_true(false)
  }
  match app.scene.global_position(grand) {
    Some((x, y)) => {
      assert_true((x - 14.0).abs() < 1.0e-9)
      assert_true((y - 7.0).abs() < 1.0e-9)
    }
    None => assert_true(false)
  }
}

///|
test "asset server hot-reload and glb validation" {
  let app = @moongame.new_app()
  let wav = @moonaudio.encode_wav({
    format: { sample_rate: 48000, channels: 1, },
    samples: [0.0, 0.5, -0.5],
  })
  let h1 = match app.assets.load_wav("sfx/hit.wav", wav) {
    Ok(h) => h
    Err(_) => {
      assert_true(false)
      { id: 0, path: "", generation: 0, }
    }
  }
  assert_eq(h1.generation, 1)
  match app.assets.reload("sfx/hit.wav", wav) {
    Some(h2) => assert_eq(h2.generation, 2)
    None => assert_true(false)
  }

  let glb = @moongltf.sample_triangle_glb()
  match app.assets.load_glb("models/tri.glb", glb) {
    Ok(hg) => assert_eq(app.assets.state(hg), @spec.AssetState::Loaded)
    Err(_) => assert_true(false)
  }
}

///|
test "app fixed update drives moonphys 2d world" {
  let app = @moongame.default_app(fixed_dt=1.0 / 60.0)
  let ib = app.add_circle(0.0, 5.0, 1.0, 0.5)
  let _ = app.step(0.5)
  assert_true(app.physics.bodies[ib].y < 5.0)
}
