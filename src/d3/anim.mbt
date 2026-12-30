// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
/// Transition edge connecting two animation states under a named trigger.
#derive(Eq, Debug)
pub(all) struct AnimTransition {
  from_state : String
  to_state : String
  trigger : String
  blend_sec : Double
}

///|
/// Lightweight skeletal animation state machine with inertial blend timers.
pub struct AnimFsm {
  mut current : String
  mut blend_remaining : Double
  transitions : Array[AnimTransition]
}

///|
/// Create an animation state machine starting in `initial`.
pub fn AnimFsm::new(initial : String) -> AnimFsm {
  { current: initial, blend_remaining: 0.0, transitions: [], }
}

///|
/// Register a transition rule between two states.
pub fn AnimFsm::add_transition(
  self : AnimFsm,
  from_state : String,
  to_state : String,
  trigger : String,
  blend_sec~ : Double = 0.2,
) -> Unit {
  self.transitions.push({ from_state, to_state, trigger, blend_sec, })
}

///|
/// Fire `trigger` and transition if a matching edge leaves the active state.
pub fn AnimFsm::fire(self : AnimFsm, trigger : String) -> Bool {
  for tr in self.transitions {
    if tr.from_state == self.current && tr.trigger == trigger {
      self.current = tr.to_state
      self.blend_remaining = if tr.blend_sec > 0.0 { tr.blend_sec } else { 0.0 }
      return true
    }
  }
  false
}

///|
/// Advance the active blend timer by `dt` seconds.
pub fn AnimFsm::step(self : AnimFsm, dt : Double) -> Unit {
  if dt > 0.0 && self.blend_remaining > 0.0 {
    let next = self.blend_remaining - dt
    self.blend_remaining = if next > 0.0 { next } else { 0.0 }
  }
}

///|
/// Secondary spring-bone simulation node for hair, capes, or ribbons.
pub struct SpringBone {
  mut pos_x : Double
  mut pos_y : Double
  mut vel_x : Double
  mut vel_y : Double
  stiffness : Double
  damping : Double
}

///|
/// Create a spring-bone node anchored at `(x, y)`.
pub fn SpringBone::new(
  x : Double,
  y : Double,
  stiffness~ : Double = 60.0,
  damping~ : Double = 8.0,
) -> SpringBone {
  { pos_x: x, pos_y: y, vel_x: 0.0, vel_y: 0.0, stiffness, damping, }
}

///|
/// Integrate the spring toward target anchor `(tx, ty)` over `dt` seconds.
pub fn SpringBone::step(
  self : SpringBone,
  tx : Double,
  ty : Double,
  dt : Double,
) -> (Double, Double) {
  if dt <= 0.0 {
    return (self.pos_x, self.pos_y)
  }
  let ax = (tx - self.pos_x) * self.stiffness - self.vel_x * self.damping
  let ay = (ty - self.pos_y) * self.stiffness - self.vel_y * self.damping
  self.vel_x += ax * dt
  self.vel_y += ay * dt
  self.pos_x += self.vel_x * dt
  self.pos_y += self.vel_y * dt
  (self.pos_x, self.pos_y)
}

///|
/// Skeletal animation driver uniting FSM, foot-plant IK, spring bones, and root motion.
pub struct SkelAnimDriver {
  fsm : AnimFsm
  thigh_len : Double
  shin_len : Double
  mut root_delta_x : Double
  mut root_delta_y : Double
}

///|
/// Create a skeletal animation driver starting in `initial_state`.
pub fn SkelAnimDriver::new(
  initial_state : String,
  thigh_len~ : Double = 0.45,
  shin_len~ : Double = 0.45,
) -> SkelAnimDriver {
  {
    fsm: AnimFsm::new(initial_state),
    thigh_len,
    shin_len,
    root_delta_x: 0.0,
    root_delta_y: 0.0,
  }
}

///|
/// Solve foot-plant two-bone IK against the ground height sampled at `(foot_x, foot_y)`.
pub fn SkelAnimDriver::plant_foot(
  self : SkelAnimDriver,
  foot_x : Double,
  ground_y : Double,
) -> ((Double, Double), (Double, Double)) {
  solve_limb_ik(self.thigh_len, self.shin_len, foot_x, ground_y)
}

///|
/// Record root motion displacement for the current fixed step.
pub fn SkelAnimDriver::push_root_motion(
  self : SkelAnimDriver,
  dx : Double,
  dy : Double,
) -> Unit {
  self.root_delta_x += dx
  self.root_delta_y += dy
}

///|
/// Consume accumulated root motion displacement to feed a physics controller.
pub fn SkelAnimDriver::drain_root_motion(
  self : SkelAnimDriver,
) -> (Double, Double) {
  let out = (self.root_delta_x, self.root_delta_y)
  self.root_delta_x = 0.0
  self.root_delta_y = 0.0
  out
}
