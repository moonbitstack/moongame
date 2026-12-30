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
}

///|
/// Create a default physically based material.
pub fn Material3D::pbr(
  name : String,
  metallic~ : Double = 0.0,
  roughness~ : Double = 0.5,
  albedo_hex~ : UInt32 = 0xFFFFFFFFU,
) -> Material3D {
  { name, mode: MaterialMode::Pbr(metallic~, roughness~), albedo_hex, }
}

///|
/// Create a cel-shaded toon material with stepped lighting bands and outline width.
pub fn Material3D::toon(
  name : String,
  bands~ : Int32 = 3,
  outline~ : Double = 0.02,
  albedo_hex~ : UInt32 = 0xFFFFFFFFU,
) -> Material3D {
  { name, mode: MaterialMode::Toon(bands~, outline~), albedo_hex, }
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
  )
  Point(
    x~ : Double,
    y~ : Double,
    z~ : Double,
    radius~ : Double,
    intensity~ : Double,
  )
}

///|
/// Skin a single 3D vertex using dual-quaternion skinning from `moonskel`.
pub fn skin_point_dqs(
  tx : Double,
  ty : Double,
  tz : Double,
  point : (Double, Double, Double),
) -> (Double, Double, Double) {
  let xform = @skel_spec.Transform::from_pos(tx, ty, tz)
  @moonskel.dual_quat_skin_point(xform, point)
}

///|
/// Solve a 2D two-bone inverse kinematics chain via `moonskel`.
pub fn solve_limb_ik(
  l1 : Double,
  l2 : Double,
  tx : Double,
  ty : Double,
) -> ((Double, Double), (Double, Double)) {
  @moonskel.two_bone_ik_2d(l1, l2, tx, ty)
}

///|
/// Declarative 3D stage aggregating materials, lights, and mesh node ids.
pub struct Stage3D {
  materials : Array[Material3D]
  lights : Array[Light3D]
  nodes : Array[String]
}

///|
/// Create an empty 3D stage descriptor.
pub fn Stage3D::new() -> Stage3D {
  { materials: [], lights: [], nodes: [], }
}

///|
/// Register a material and return its slot index.
pub fn Stage3D::add_material(self : Stage3D, mat : Material3D) -> Int32 {
  let idx = self.materials.length()
  self.materials.push(mat)
  idx
}

///|
/// Add a directional or point light to the 3D stage.
pub fn Stage3D::add_light(self : Stage3D, light : Light3D) -> Unit {
  self.lights.push(light)
}

///|
/// Attach a named mesh or glTF node to the stage.
pub fn Stage3D::add_node(self : Stage3D, name : String) -> Unit {
  self.nodes.push(name)
}
