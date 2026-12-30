// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Apply radial deadzone remapping to a 2D analog stick vector.
pub fn apply_deadzone(
  x : Double,
  y : Double,
  deadzone : Double,
) -> (Double, Double) {
  let dz = if deadzone < 0.0 {
    0.0
  } else if deadzone >= 1.0 {
    0.99
  } else {
    deadzone
  }
  let mag = (x * x + y * y).sqrt()
  if mag <= dz || mag <= 0.0 {
    return (0.0, 0.0)
  }
  let clamped = if mag > 1.0 { 1.0 } else { mag }
  let scaled = (clamped - dz) / (1.0 - dz)
  let inv = scaled / mag
  (x * inv, y * inv)
}

///|
/// Action state with edge detection and configurable input buffer window.
#derive(Eq, Debug)
pub(all) struct ActionState {
  pressed : Bool
  prev_pressed : Bool
  buffer_left : Int32
}

///|
/// Create an idle action state.
pub fn ActionState::idle() -> ActionState {
  { pressed: false, prev_pressed: false, buffer_left: 0, }
}

///|
/// Whether the action became active on this frame.
pub fn ActionState::just_pressed(self : ActionState) -> Bool {
  self.pressed && !self.prev_pressed
}

///|
/// Whether the action was released on this frame.
pub fn ActionState::just_released(self : ActionState) -> Bool {
  !self.pressed && self.prev_pressed
}

///|
/// Whether the action is active or still inside its pre-input buffer window.
pub fn ActionState::is_buffered(self : ActionState) -> Bool {
  self.pressed || self.buffer_left > 0
}

///|
/// Map named gameplay actions to key bindings, deadzones, and frame states.
pub struct InputMap {
  bindings : Map[String, Array[String]]
  states : Map[String, ActionState]
  buffer_frames : Int32
}

///|
/// Create an empty input map with the given input-buffer length in frames.
pub fn InputMap::new(buffer_frames~ : Int32 = 6) -> InputMap {
  {
    bindings: Map([]),
    states: Map([]),
    buffer_frames: if buffer_frames < 0 {
      0
    } else {
      buffer_frames
    },
  }
}

///|
/// Bind a semantic action name to a list of input chord tokens.
pub fn InputMap::bind(
  self : InputMap,
  action : String,
  keys : Array[String],
) -> Unit {
  self.bindings[action] = keys
  if !self.states.contains(action) {
    self.states[action] = ActionState::idle()
  }
}

///|
/// Update all registered action states from the set of currently pressed keys.
pub fn InputMap::update(self : InputMap, pressed_keys : Array[String]) -> Unit {
  for action, keys in self.bindings {
    let mut down = false
    for key in keys {
      for active in pressed_keys {
        if key == active {
          down = true
          break
        }
      }
      if down {
        break
      }
    }
    let prev = match self.states.get(action) {
      Some(s) => s
      None => ActionState::idle()
    }
    let buf = if down {
      self.buffer_frames
    } else if prev.buffer_left > 0 {
      prev.buffer_left - 1
    } else {
      0
    }
    self.states[action] = {
      pressed: down,
      prev_pressed: prev.pressed,
      buffer_left: buf,
    }
  }
}

///|
/// Retrieve the current state for `action`, or idle if unbound.
pub fn InputMap::state(self : InputMap, action : String) -> ActionState {
  match self.states.get(action) {
    Some(s) => s
    None => ActionState::idle()
  }
}

///|
/// Encode up to 32 bound actions into a compact rollback bitmask.
pub fn InputMap::pack_bits(self : InputMap, order : Array[String]) -> UInt32 {
  let mut mask = 0U
  let limit = if order.length() > 32 { 32 } else { order.length() }
  for i = 0; i < limit; i = i + 1 {
    if self.state(order[i]).pressed {
      mask = mask | (1U << i)
    }
  }
  mask
}
