///|
test "stage order ranks every stage from zero to five" {
  let stages : Array[@spec.Stage] = [
    @spec.Stage::Startup,
    @spec.Stage::PreUpdate,
    @spec.Stage::FixedUpdate,
    @spec.Stage::Update,
    @spec.Stage::PostUpdate,
    @spec.Stage::Render,
  ]
  for i = 0; i < stages.length(); i = i + 1 {
    assert_eq(stages[i].order(), i)
  }
  assert_true(@spec.Stage::Startup.order() < @spec.Stage::Render.order())
}

///|
test "time advance counts fixed steps and keeps leftover below one step" {
  let t = @spec.Time::new(fixed_dt=0.02)
  assert_eq(t.advance(0.0), 0)
  assert_eq(t.frame, 1)
  assert_eq(t.fixed_steps, 0)
  assert_eq(t.accumulator, 0.0)

  assert_eq(t.advance(0.04), 2)
  assert_eq(t.fixed_steps, 2)
  assert_eq(t.accumulator, 0.0)
  assert_eq(t.dt, 0.04)
  assert_true((t.elapsed - 0.04).abs() < 1.0e-12)

  let steps = t.advance(0.01)
  assert_eq(steps, 0)
  assert_eq(t.accumulator, 0.01)
  assert_eq(t.advance(0.01), 1)
  assert_eq(t.accumulator, 0.0)
}

///|
test "time advance stays drift free over many fixed steps" {
  let t = @spec.Time::new(fixed_dt=1.0 / 60.0)
  for _i = 0; _i < 600; _i = _i + 1 {
    assert_eq(t.advance(1.0 / 60.0), 1)
  }
  assert_eq(t.fixed_steps, 600)
  assert_true(t.accumulator.abs() < 1.0e-9)
}

///|
test "plugin registry keeps hooks of every stage in order" {
  let reg = @spec.PluginRegistry::new()
  assert_eq(reg.registered.length(), 0)
  let log : Array[String] = []
  reg.add_startup(fn() { log.push("startup") })
  reg.add_fixed_update(fn(_dt) { log.push("fixed") })
  reg.add_update(fn(_dt) { log.push("update") })
  reg.add_render(fn() { log.push("render") })
  assert_eq(reg.on_startup.length(), 1)
  assert_eq(reg.on_fixed_update.length(), 1)
  assert_eq(reg.on_update.length(), 1)
  assert_eq(reg.on_render.length(), 1)
  reg.on_startup[0]()
  reg.on_fixed_update[0](0.5)
  reg.on_update[0](0.25)
  reg.on_render[0]()
  assert_eq(log, ["startup", "fixed", "update", "render"])
}

///|
test "asset handle, asset state, and transform value semantics" {
  let a : @spec.AssetHandle = { id: 1, path: "hero.glb", generation: 1, }
  let b : @spec.AssetHandle = { id: 1, path: "hero.glb", generation: 2, }
  assert_true(a != b)
  assert_eq(a.id, 1)
  assert_eq(a.path, "hero.glb")
  assert_eq(@spec.AssetState::Loaded == @spec.AssetState::Loaded, true)
  assert_true(@spec.AssetState::Pending != @spec.AssetState::Failed)
  let x : @spec.Transform2D = { x: 1.5, y: -2.0, rot: 0.25, }
  let y : @spec.Transform2D = { x: 1.5, y: -2.0, rot: 0.25, }
  assert_eq(x, y)
  assert_eq(x.rot, 0.25)
}
