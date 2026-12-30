// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Deadzone shape applied to analog stick inputs.
#derive(Eq, Debug)
pub(all) enum DeadzoneMode {
  Radial
  Axial
}

///|
/// Apply deadzone remapping and optional response exponent to a 1D axis.
pub fn remap_axis(
  raw : Double,
  deadzone : Double,
  curve~ : Double = 1.0,
) -> Double {
  let dz = if deadzone < 0.0 {
    0.0
  } else if deadzone >= 1.0 {
    0.99
  } else {
    deadzone
  }
  let mag = raw.abs()
  if mag <= dz {
    return 0.0
  }
  let clamped = if mag > 1.0 { 1.0 } else { mag }
  let scaled = (clamped - dz) / (1.0 - dz)
  let curved = if curve == 1.0 { scaled } else { @math.pow(scaled, curve) }
  if raw < 0.0 {
    -curved
  } else {
    curved
  }
}

///|
/// Apply radial or axial deadzone remapping to a 2D analog stick vector.
pub fn apply_deadzone(
  x : Double,
  y : Double,
  deadzone : Double,
  mode~ : DeadzoneMode = DeadzoneMode::Radial,
) -> (Double, Double) {
  match mode {
    Axial => (remap_axis(x, deadzone), remap_axis(y, deadzone))
    Radial => {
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
  }
}

///|
/// Standard 16-button gamepad snapshot with dual analog sticks and triggers.
#derive(Eq, Debug)
pub(all) struct GamepadState {
  buttons : UInt32
  left_x : Double
  left_y : Double
  right_x : Double
  right_y : Double
  left_trigger : Double
  right_trigger : Double
}

///|
/// Create a neutral gamepad state with zeroed sticks and no buttons pressed.
pub fn GamepadState::neutral() -> GamepadState {
  {
    buttons: 0U,
    left_x: 0.0,
    left_y: 0.0,
    right_x: 0.0,
    right_y: 0.0,
    left_trigger: 0.0,
    right_trigger: 0.0,
  }
}

///|
/// Return the deadzone-filtered left stick vector.
pub fn GamepadState::left_stick(
  self : GamepadState,
  deadzone~ : Double = 0.15,
) -> (Double, Double) {
  apply_deadzone(self.left_x, self.left_y, deadzone)
}

///|
/// Return the deadzone-filtered right stick vector.
pub fn GamepadState::right_stick(
  self : GamepadState,
  deadzone~ : Double = 0.15,
) -> (Double, Double) {
  apply_deadzone(self.right_x, self.right_y, deadzone)
}

///|
/// Active touch contact point tracked for multi-touch mobile/web input.
#derive(Eq, Debug)
pub(all) struct TouchPoint {
  id : Int32
  x : Double
  y : Double
}

///|
/// Normalized multi-device hub combining keyboard, pointer, touch, and gamepad.
pub struct DeviceHub {
  keys : Array[String]
  mut pointer_x : Double
  mut pointer_y : Double
  mut pointer_down : Bool
  touches : Array[TouchPoint]
  mut gamepad : GamepadState
}

///|
/// Create an empty device hub.
pub fn DeviceHub::new() -> DeviceHub {
  {
    keys: [],
    pointer_x: 0.0,
    pointer_y: 0.0,
    pointer_down: false,
    touches: [],
    gamepad: GamepadState::neutral(),
  }
}

///|
/// Record a pressed keyboard token if not already present.
pub fn DeviceHub::key_down(self : DeviceHub, token : String) -> Unit {
  for existing in self.keys {
    if existing == token {
      return
    }
  }
  self.keys.push(token)
}

///|
/// Release a keyboard token.
pub fn DeviceHub::key_up(self : DeviceHub, token : String) -> Unit {
  let mut idx = -1
  for i = 0; i < self.keys.length(); i = i + 1 {
    if self.keys[i] == token {
      idx = i
      break
    }
  }
  if idx >= 0 {
    let _ = self.keys.remove(idx)
  }
}

///|
/// Update pointer position and primary button state.
pub fn DeviceHub::set_pointer(
  self : DeviceHub,
  x : Double,
  y : Double,
  down : Bool,
) -> Unit {
  self.pointer_x = x
  self.pointer_y = y
  self.pointer_down = down
}

///|
/// Replace the active gamepad snapshot.
pub fn DeviceHub::set_gamepad(self : DeviceHub, pad : GamepadState) -> Unit {
  self.gamepad = pad
}

///|
/// Collect unified pressed tokens from keyboard and gamepad button bits.
pub fn DeviceHub::collect_tokens(self : DeviceHub) -> Array[String] {
  let out = self.keys.copy()
  for i = 0; i < 16; i = i + 1 {
    if (self.gamepad.buttons & (1U << i)) != 0U {
      out.push("Pad" + i.to_string())
    }
  }
  if self.pointer_down {
    out.push("MouseLeft")
  }
  out
}
