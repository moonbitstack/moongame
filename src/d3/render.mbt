// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Shading model selected for a 3D mesh node.
#derive(Eq, Debug)
pub(all) enum MaterialMode {
  Pbr(metallic~ : Double, roughness~ : Double)
  Toon(bands~ : Int32, outline~ : Double)
  Unlit
}

///|
/// 3D renderable material descriptor bridged to `moon3d`.
#derive(Eq, Debug)
pub(all) struct Material3D {
  name : String
  mode : MaterialMode
  albedo_hex : UInt32
  alpha_blend : Bool
}

///|
/// Create a physically based material descriptor.
pub fn Material3D::pbr(
  name : String,
  metallic~ : Double = 0.0,
  roughness~ : Double = 0.5,
  albedo_hex~ : UInt32 = 0xFFFFFFFFU,
  alpha_blend~ : Bool = false,
) -> Material3D {
  {
    name,
    mode: MaterialMode::Pbr(metallic~, roughness~),
    albedo_hex,
    alpha_blend,
  }
}

///|
/// Create a cel-shaded toon material with stepped bands and outline width.
pub fn Material3D::toon(
  name : String,
  bands~ : Int32 = 3,
  outline~ : Double = 0.02,
  albedo_hex~ : UInt32 = 0xFFFFFFFFU,
) -> Material3D {
  {
    name,
    mode: MaterialMode::Toon(bands~, outline~),
    albedo_hex,
    alpha_blend: false,
  }
}

///|
/// 3D mesh submission record pairing geometry id, material index, and depth key.
#derive(Eq, Debug)
pub(all) struct Mesh3D {
  name : String
  mesh_id : Int32
  material_idx : Int32
  depth : Double
  cast_shadow : Bool
}

///|
/// 3D perspective camera parameters synchronized to the render backend.
#derive(Eq, Debug)
pub(all) struct Camera3D {
  x : Double
  y : Double
  z : Double
  fov_deg : Double
  near : Double
  far : Double
}

///|
/// Light primitive synchronized into the 3D scene pass.
#derive(Eq, Debug)
pub(all) enum Light3D {
  Directional(
    dir_x~ : Double,
    dir_y~ : Double,
    dir_z~ : Double,
    intensity~ : Double,
    cascades~ : Int32,
  )
  Point(
    x~ : Double,
    y~ : Double,
    z~ : Double,
    radius~ : Double,
    intensity~ : Double,
  )
  Spot(
    x~ : Double,
    y~ : Double,
    z~ : Double,
    dir_y~ : Double,
    angle_deg~ : Double,
    intensity~ : Double,
  )
}

///|
/// Post-processing pipeline toggles for HDR tone mapping and bloom.
#derive(Eq, Debug)
pub(all) struct PostConfig {
  bloom : Bool
  bloom_threshold : Double
  exposure : Double
}

///|
/// Default neutral HDR post-processing configuration.
pub fn PostConfig::default() -> PostConfig {
  { bloom: true, bloom_threshold: 1.0, exposure: 1.0, }
}

///|
/// Renderable 3D Gaussian splat cloud descriptor.
#derive(Eq, Debug)
pub(all) struct SplatCloud3D {
  name : String
  splat_count : Int32
}

///|
/// Render queue sorting opaque and transparent 3D meshes for `Render3dPlugin`.
pub struct RenderQueue3D {
  materials : Array[Material3D]
  lights : Array[Light3D]
  meshes : Array[Mesh3D]
  splats : Array[SplatCloud3D]
  mut camera : Camera3D
  mut post : PostConfig
}

///|
/// Create an empty 3D render queue with default perspective camera and post config.
pub fn RenderQueue3D::new() -> RenderQueue3D {
  {
    materials: [],
    lights: [],
    meshes: [],
    splats: [],
    camera: { x: 0.0, y: 2.0, z: 6.0, fov_deg: 60.0, near: 0.1, far: 1000.0, },
    post: PostConfig::default(),
  }
}

///|
/// Register a material and return its slot index.
pub fn RenderQueue3D::add_material(
  self : RenderQueue3D,
  mat : Material3D,
) -> Int32 {
  let idx = self.materials.length()
  self.materials.push(mat)
  idx
}

///|
/// Submit a mesh instance into the current frame queue.
pub fn RenderQueue3D::submit_mesh(self : RenderQueue3D, mesh : Mesh3D) -> Unit {
  self.meshes.push(mesh)
}

///|
/// Register a directional, point, or spot light.
pub fn RenderQueue3D::add_light(self : RenderQueue3D, light : Light3D) -> Unit {
  self.lights.push(light)
}

///|
/// Queue a 3D Gaussian splat cloud for the transparent pass.
pub fn RenderQueue3D::add_splat_cloud(
  self : RenderQueue3D,
  cloud : SplatCloud3D,
) -> Unit {
  self.splats.push(cloud)
}

///|
/// Update the active 3D camera.
pub fn RenderQueue3D::set_camera(self : RenderQueue3D, cam : Camera3D) -> Unit {
  self.camera = cam
}

///|
/// Update HDR post-processing parameters.
pub fn RenderQueue3D::set_post(self : RenderQueue3D, post : PostConfig) -> Unit {
  self.post = post
}

///|
/// Sort and partition queued meshes into `(opaque_front_to_back, transparent_back_to_front)`.
pub fn RenderQueue3D::sort_passes(
  self : RenderQueue3D,
) -> (Array[Mesh3D], Array[Mesh3D]) {
  let solid : Array[Mesh3D] = []
  let trans : Array[Mesh3D] = []
  for mesh in self.meshes {
    let is_alpha = if mesh.material_idx >= 0 &&
      mesh.material_idx < self.materials.length() {
      self.materials[mesh.material_idx].alpha_blend
    } else {
      false
    }
    if is_alpha {
      trans.push(mesh)
    } else {
      solid.push(mesh)
    }
  }
  solid.sort_by(fn(a, b) { a.depth.compare(b.depth) })
  trans.sort_by(fn(a, b) { b.depth.compare(a.depth) })
  (solid, trans)
}
