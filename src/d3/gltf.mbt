// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Descriptor for a single node inside a parsed glTF 2.0 scene hierarchy.
#derive(Eq, Debug)
pub(all) struct GltfNodeDesc {
  name : String
  parent_idx : Int32
  mesh_name : String?
  material_idx : Int32
  skin_idx : Int32
}

///|
/// GPU-instanced batch descriptor mirroring `EXT_mesh_gpu_instancing`.
#derive(Eq, Debug)
pub(all) struct GltfInstancedBatch {
  mesh_name : String
  instance_count : Int32
}

///|
/// Complete glTF scene descriptor ready to spawn into `RenderQueue3D`.
pub struct GltfSceneDesc {
  path : String
  generation : Int32
  nodes : Array[GltfNodeDesc]
  materials : Array[Material3D]
  lights : Array[Light3D]
  instances : Array[GltfInstancedBatch]
}

///|
/// Create an empty glTF scene descriptor.
pub fn GltfSceneDesc::new(
  path : String,
  generation~ : Int32 = 1,
) -> GltfSceneDesc {
  { path, generation, nodes: [], materials: [], lights: [], instances: [], }
}

///|
/// Summary of entities spawned from a glTF scene asset.
#derive(Eq, Debug)
pub(all) struct GltfSpawned {
  path : String
  generation : Int32
  node_count : Int32
  mesh_count : Int32
  light_count : Int32
  instance_total : Int32
}

///|
/// Spawner that expands glTF hierarchies, materials, lights, and GPU instances.
pub struct GltfSceneSpawner {
  spawned : Map[String, GltfSpawned]
}

///|
/// Create an empty glTF scene spawner.
pub fn GltfSceneSpawner::new() -> GltfSceneSpawner {
  { spawned: Map([]), }
}

///|
/// Expand `desc` into `queue` and record reload generation metadata.
pub fn GltfSceneSpawner::spawn(
  self : GltfSceneSpawner,
  desc : GltfSceneDesc,
  queue : RenderQueue3D,
) -> GltfSpawned {
  let mat_offset = queue.materials.length()
  for mat in desc.materials {
    let _ = queue.add_material(mat)
  }
  for light in desc.lights {
    queue.add_light(light)
  }
  let mut meshes = 0
  for i = 0; i < desc.nodes.length(); i = i + 1 {
    let node = desc.nodes[i]
    match node.mesh_name {
      Some(mesh_name) => {
        meshes += 1
        let mat_idx = if node.material_idx >= 0 {
          mat_offset + node.material_idx
        } else {
          -1
        }
        queue.submit_mesh({
          name: mesh_name,
          mesh_id: i,
          material_idx: mat_idx,
          depth: i.to_double(),
          cast_shadow: true,
        })
      }
      None => ()
    }
  }
  let mut inst_total = 0
  for batch in desc.instances {
    inst_total += batch.instance_count
  }
  let summary : GltfSpawned = {
    path: desc.path,
    generation: desc.generation,
    node_count: desc.nodes.length(),
    mesh_count: meshes,
    light_count: desc.lights.length(),
    instance_total: inst_total,
  }
  self.spawned[desc.path] = summary
  summary
}

///|
/// Return whether a newer generation of `path` requires re-spawning.
pub fn GltfSceneSpawner::needs_reload(
  self : GltfSceneSpawner,
  path : String,
  latest_gen : Int32,
) -> Bool {
  match self.spawned.get(path) {
    Some(prev) => latest_gen > prev.generation
    None => true
  }
}
