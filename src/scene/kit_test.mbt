// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
priv struct V1ToV2Migrator {
  ver : Int32
}

///|
impl @scene.SceneMigrator for V1ToV2Migrator with fn from_version(self) {
  self.ver
}

///|
impl @scene.SceneMigrator for V1ToV2Migrator with fn to_version(self) {
  self.ver + 1
}

///|
impl @scene.SceneMigrator for V1ToV2Migrator with fn migrate(self, p) {
  { name: p.name, version: self.ver + 1, nodes: p.nodes, }
}

///|
test "SpriteBatch merges sprites sharing texture and z order" {
  let batch = @scene.SpriteBatch::new()
  batch.push({
    texture_id: 2,
    x: 0.0,
    y: 0.0,
    w: 8.0,
    h: 8.0,
    z_order: 1,
    u0: 0.0,
    v0: 0.0,
    u1: 1.0,
    v1: 1.0,
  })
  batch.push({
    texture_id: 1,
    x: 0.0,
    y: 0.0,
    w: 8.0,
    h: 8.0,
    z_order: 0,
    u0: 0.0,
    v0: 0.0,
    u1: 1.0,
    v1: 1.0,
  })
  batch.push({
    texture_id: 1,
    x: 8.0,
    y: 0.0,
    w: 8.0,
    h: 8.0,
    z_order: 0,
    u0: 0.0,
    v0: 0.0,
    u1: 1.0,
    v1: 1.0,
  })
  let out = batch.flush()
  assert_eq(out.length(), 2)
  assert_eq(out[0], { texture_id: 1, z_order: 0, count: 2, })
  assert_eq(out[1], { texture_id: 2, z_order: 1, count: 1, })
}

///|
test "Tilemap merges solid collision spans and atlas computes UVs" {
  let atlas : @scene.TextureAtlas = { texture_id: 7, cols: 2, rows: 2, }
  assert_eq(atlas.uv_rect(3), (0.5, 0.5, 1.0, 1.0))

  let map = @scene.Tilemap::new(4, 2, tile_size=16.0)
  map.set_tile(0, 0, 1)
  map.set_tile(1, 0, 1)
  map.set_tile(3, 0, 1)
  let rects = map.solid_rects()
  assert_eq(rects, [(0.0, 0.0, 32.0, 16.0), (48.0, 0.0, 16.0, 16.0)])

  let light : @scene.PointLight2D = {
    x: 0.0,
    y: 0.0,
    radius: 10.0,
    intensity: 2.0,
  }
  assert_eq(light.sample(0.0, 0.0), 2.0)
  assert_eq(light.sample(12.0, 0.0), 0.0)
}

///|
test "Stage3D DQS skinning, IK, and Prefab overrides/migration" {
  let stage = @scene.Stage3D::new()
  let _ = stage.add_material(@scene.Material3D::pbr("metal", metallic=0.9))
  let _ = stage.add_material(@scene.Material3D::toon("hero", bands=4))
  stage.add_light(
    @scene.Light3D::Directional(dir_x=0.0, dir_y=-1.0, dir_z=0.0, intensity=1.0),
  )
  stage.add_node("hero_mesh")
  assert_eq(stage.materials.length(), 2)
  let skinned = @scene.skin_point_dqs(2.0, 3.0, -1.0, (1.0, 1.0, 1.0))
  assert_true((skinned.0 - 3.0).abs() < 1.0e-9)
  assert_true((skinned.1 - 4.0).abs() < 1.0e-9)
  assert_true((skinned.2 - 0.0).abs() < 1.0e-9)
  let (_, _) = @scene.solve_limb_ik(1.0, 1.0, 1.5, 0.0)

  let prefab = @scene.Prefab::new("room", version=1)
  prefab.add_node("root", 10.0, 20.0, props=Map([("hp", "100")]))
  prefab.add_node("child", 5.0, -5.0, parent="root")
  let overridden = prefab.apply_overrides("root", Map([("hp", "250")]))
  assert_eq(overridden.nodes[0].props.get("hp"), Some("250"))

  let mig : V1ToV2Migrator = { ver: 1, }
  let upgraded = @scene.migrate_prefab(overridden, [mig])
  assert_eq(upgraded.version, 2)
  let g = @scene.SceneGraph::new()
  let ents = upgraded.spawn_into(g)
  g.propagate_transforms()
  assert_eq(g.global_position(ents[1]), Some((15.0, 15.0)))
}
