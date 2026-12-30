// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "RenderQueue3D partitions and sorts opaque and transparent passes" {
  let q = @d3.RenderQueue3D::new()
  let opaque_m = q.add_material(@d3.Material3D::toon("clay", bands=3))
  let glass_m = q.add_material(@d3.Material3D::pbr("glass", alpha_blend=true))
  q.submit_mesh({
    name: "far_wall",
    mesh_id: 1,
    material_idx: opaque_m,
    depth: 10.0,
    cast_shadow: true,
  })
  q.submit_mesh({
    name: "near_wall",
    mesh_id: 2,
    material_idx: opaque_m,
    depth: 2.0,
    cast_shadow: true,
  })
  q.submit_mesh({
    name: "pane_near",
    mesh_id: 3,
    material_idx: glass_m,
    depth: 1.0,
    cast_shadow: false,
  })
  q.submit_mesh({
    name: "pane_far",
    mesh_id: 4,
    material_idx: glass_m,
    depth: 8.0,
    cast_shadow: false,
  })
  let (op, tr) = q.sort_passes()
  assert_eq(op[0].name, "near_wall")
  assert_eq(op[1].name, "far_wall")
  assert_eq(tr[0].name, "pane_far")
  assert_eq(tr[1].name, "pane_near")
}

///|
test "GltfSceneSpawner expands scene and detects reload generation" {
  let desc = @d3.GltfSceneDesc::new("hero.glb", generation=1)
  desc.materials.push(@d3.Material3D::pbr("armor", metallic=0.8))
  desc.lights.push(
    @d3.Light3D::Directional(
      dir_x=0.0,
      dir_y=-1.0,
      dir_z=-0.5,
      intensity=2.0,
      cascades=4,
    ),
  )
  desc.nodes.push({
    name: "root",
    parent_idx: -1,
    mesh_name: None,
    material_idx: -1,
    skin_idx: -1,
  })
  desc.nodes.push({
    name: "body",
    parent_idx: 0,
    mesh_name: Some("hero_mesh"),
    material_idx: 0,
    skin_idx: 0,
  })
  desc.instances.push({ mesh_name: "grass", instance_count: 512, })

  let q = @d3.RenderQueue3D::new()
  let spawner = @d3.GltfSceneSpawner::new()
  let res = spawner.spawn(desc, q)
  assert_eq(res.node_count, 2)
  assert_eq(res.mesh_count, 1)
  assert_eq(res.light_count, 1)
  assert_eq(res.instance_total, 512)
  assert_true(!spawner.needs_reload("hero.glb", 1))
  assert_true(spawner.needs_reload("hero.glb", 2))
}

///|
test "SkelAnimDriver runs FSM, DQS skinning, IK, spring bones, and root motion" {
  let driver = @d3.SkelAnimDriver::new("idle")
  driver.fsm.add_transition("idle", "run", "move", blend_sec=0.15)
  assert_true(driver.fsm.fire("move"))
  assert_eq(driver.fsm.current, "run")
  driver.fsm.step(0.1)
  assert_true(driver.fsm.blend_remaining > 0.0)
  let skinned = @d3.skin_point_dqs(1.0, 2.0, 3.0, (0.5, 0.0, 0.0))
  assert_true((skinned.0 - 1.5).abs() < 1.0e-6)
  let _ = driver.plant_foot(0.3, -0.5)
  let spring = @d3.SpringBone::new(0.0, 0.0)
  let pos = spring.step(1.0, 0.0, 0.016)
  assert_true(pos.0 > 0.0)
  driver.push_root_motion(0.2, 0.0)
  assert_eq(driver.drain_root_motion(), (0.2, 0.0))
  assert_eq(driver.drain_root_motion(), (0.0, 0.0))
}
